package storage

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"github.com/Waycoolers/fmlbot/pkg/errs"
	"github.com/Waycoolers/fmlbot/pkg/middlewares"
	"github.com/Waycoolers/fmlbot/pkg/plans"
	"github.com/Waycoolers/fmlbot/services/api/internal/domain"
	"github.com/Waycoolers/fmlbot/services/api/internal/handlers"
	"github.com/Waycoolers/fmlbot/services/api/internal/usecases"
	"github.com/jmoiron/sqlx"
)

func testPlanLifecycle(t *testing.T, db *sqlx.DB, pairVersion int64) int64 {
	t.Helper()
	ctx := context.Background()
	store := &plansRepo{db: db}
	must := func(err error) {
		t.Helper()
		if err != nil {
			t.Fatal(err)
		}
	}
	start := time.Now().UTC().Add(2 * time.Hour).Truncate(time.Minute)
	proposal := plans.Proposal{
		Pair:     plans.Pair{PartnerID: 2, Version: pairVersion},
		DraftID:  "9a01020304050607",
		StartsAt: start,
		Card: plans.Card{
			Title: "Пикник у окна", DurationMinutes: 45, EstimatedCost: "до 500 ₽",
			Preparation: "Заварите чай", Steps: []string{"Накройте стол", "Включите любимую музыку"},
			Backup: "Если устали, оставьте только чай и музыку",
		},
	}
	created, err := store.CreatePlan(ctx, 1, proposal)
	must(err)
	duplicate, err := store.CreatePlan(ctx, 1, proposal)
	must(err)
	if created.ID != duplicate.ID || created.Status != plans.Pending || created.ProposedBy != 1 {
		t.Fatalf("unexpected proposal or duplicate: %+v, %+v", created, duplicate)
	}
	if _, err = store.GetPlan(ctx, 3, created.ID); !errors.Is(err, errs.ErrPlanNotFound) {
		t.Fatalf("outsider could read plan: %v", err)
	}
	listed, err := store.ListPlans(ctx, 2, time.Now())
	must(err)
	if len(listed) != 1 || listed[0].ID != created.ID {
		t.Fatalf("proposal absent from partner's plans: %+v", listed)
	}
	if _, err = store.ChangePlan(ctx, 1, created.ID, plans.Change{Action: plans.Accept, Revision: created.Revision}); !errors.Is(err, errs.ErrForbidden) {
		t.Fatalf("author could approve their own proposal: %v", err)
	}

	newTime := start.Add(30 * time.Minute)
	counter, err := store.ChangePlan(ctx, 2, created.ID, plans.Change{
		Action: plans.Reschedule, Revision: created.Revision, StartsAt: &newTime,
	})
	must(err)
	if counter.Revision != created.Revision+1 || counter.ProposedBy != 2 || !counter.StartsAt.Equal(newTime) {
		t.Fatalf("invalid counteroffer: %+v", counter)
	}
	if _, err = store.ChangePlan(ctx, 2, created.ID, plans.Change{Action: plans.Accept, Revision: created.Revision}); !errors.Is(err, errs.ErrPlanChanged) {
		t.Fatalf("obsolete button accepted the plan: %v", err)
	}

	var notices []plans.Notice
	record := func(_ context.Context, notice plans.Notice) error {
		notices = append(notices, notice)
		return nil
	}
	probe := time.Now().Add(time.Second)
	jobs, err := store.DuePlanNotices(ctx, probe)
	must(err)
	if len(jobs) != 2 {
		t.Fatalf("want initial offer and counteroffer, got %d jobs", len(jobs))
	}
	for _, job := range jobs {
		must(store.DeliverPlanNotice(ctx, job, probe, record))
	}
	if len(notices) != 1 || notices[0].ChatID != 11 || notices[0].View.Revision != counter.Revision {
		t.Fatalf("an obsolete notice was sent or the latest notice used the wrong chat: %+v", notices)
	}

	confirmed, err := store.ChangePlan(ctx, 1, created.ID, plans.Change{Action: plans.Accept, Revision: counter.Revision})
	must(err)
	if confirmed.Status != plans.Confirmed || !confirmed.StartsAt.Equal(newTime) {
		t.Fatalf("confirmation didn't keep the agreed time: %+v", confirmed)
	}
	remindAt := newTime.Add(-time.Hour)
	jobs, err = store.DuePlanNotices(ctx, remindAt.Add(-time.Second))
	must(err)
	if len(jobs) != 1 {
		t.Fatalf("reminder arrived before its time: %+v", jobs)
	}
	must(store.DeliverPlanNotice(ctx, jobs[0], time.Now().Add(time.Second), record))
	if len(notices) != 2 || notices[1].ChatID != 22 || notices[1].Reminder {
		t.Fatalf("confirmation notice missing: %+v", notices)
	}

	jobs, err = store.DuePlanNotices(ctx, remindAt)
	must(err)
	if len(jobs) != 2 {
		t.Fatalf("expected a reminder for each partner, got %d", len(jobs))
	}
	failed := errors.New("temporary Telegram failure")
	for _, job := range jobs {
		err = store.DeliverPlanNotice(ctx, job, remindAt, func(ctx context.Context, notice plans.Notice) error {
			if !notice.Reminder || notice.View.Revision != confirmed.Revision {
				t.Fatalf("invalid reminder: %+v", notice)
			}
			if notice.ChatID == 22 {
				return failed
			}
			return record(ctx, notice)
		})
		if err != nil && !errors.Is(err, failed) {
			t.Fatal(err)
		}
	}
	retryAt := remindAt.Add(time.Minute)
	jobs, err = store.DuePlanNotices(ctx, retryAt)
	must(err)
	if len(jobs) != 1 {
		t.Fatalf("expected only the failed reminder, got %d jobs", len(jobs))
	}
	must(store.DeliverPlanNotice(ctx, jobs[0], retryAt, record))
	if len(notices) != 4 || notices[2].ChatID != 11 || notices[3].ChatID != 22 || !notices[3].Reminder {
		t.Fatalf("retry duplicated a successful reminder or used the wrong chat: %+v", notices)
	}

	cancelled, err := store.ChangePlan(ctx, 2, created.ID, plans.Change{Action: plans.Cancel, Revision: confirmed.Revision})
	must(err)
	if cancelled.Status != plans.Cancelled {
		t.Fatalf("plan was not cancelled: %+v", cancelled)
	}
	return created.ID
}

func testPlanWithUnlinkedPartner(t *testing.T, db *sqlx.DB, pairVersion int64) {
	t.Helper()
	const authorID, partnerID = 1, 3
	store := &plansRepo{db: db}
	handler := handlers.New(usecases.New(&domain.Repos{Plans: store}, nil, nil), nil)
	mux := http.NewServeMux()
	mux.HandleFunc("POST /plans", handler.CreatePlan)
	mux.HandleFunc("GET /plans", handler.ListPlans)
	mux.HandleFunc("PATCH /plans/{id}", handler.ChangePlan)
	call := func(userID int64, method, path string, payload any, status int, result any) {
		t.Helper()
		body, err := json.Marshal(payload)
		if err != nil {
			t.Fatal(err)
		}
		request := httptest.NewRequest(method, path, bytes.NewReader(body))
		request = request.WithContext(context.WithValue(request.Context(), middlewares.UserIDKey, userID))
		response := httptest.NewRecorder()
		mux.ServeHTTP(response, request)
		if response.Code != status {
			t.Fatalf("%s %s returned %d, want %d: %s", method, path, response.Code, status, response.Body)
		}
		if err := json.Unmarshal(response.Body.Bytes(), result); err != nil {
			t.Fatalf("invalid response for %s %s: %v", method, path, err)
		}
	}

	proposal := plans.Proposal{
		Pair:     plans.Pair{PartnerID: partnerID, Version: pairVersion},
		DraftID:  "9a01020304050608",
		StartsAt: time.Now().UTC().Add(2 * time.Hour),
		Card: plans.Card{
			Title: "Домашняя дегустация", DurationMinutes: 45, EstimatedCost: "до 500 ₽",
			Preparation: "Подготовьте угощения", Steps: []string{"Попробуйте вслепую", "Сравните впечатления"},
			Backup: "Попробуйте три сорта чая",
		},
	}
	var created plans.View
	call(authorID, http.MethodPost, "/plans", proposal, http.StatusCreated, &created)
	if created.ID == 0 || created.Status != plans.Pending || created.Card.Title != proposal.Card.Title {
		t.Fatalf("unexpected saved plan: %+v", created)
	}

	ctx := context.Background()
	probe := time.Now().Add(time.Second)
	jobs, err := store.DuePlanNotices(ctx, probe)
	if err != nil || len(jobs) != 1 || jobs[0].PlanID != created.ID {
		t.Fatalf("expected a notice for the saved plan, got %v (%v)", jobs, err)
	}
	if err := store.DeliverPlanNotice(ctx, jobs[0], probe, func(context.Context, plans.Notice) error {
		t.Fatal("Telegram delivery attempted for an unlinked partner")
		return nil
	}); err != nil {
		t.Fatal(err)
	}
	if jobs, err := store.DuePlanNotices(ctx, probe); err != nil || len(jobs) != 0 {
		t.Fatalf("notice remained queued for the unlinked partner: %v (%v)", jobs, err)
	}

	for _, userID := range []int64{authorID, partnerID} {
		var listed []plans.Plan
		call(userID, http.MethodGet, "/plans", nil, http.StatusOK, &listed)
		if len(listed) != 1 || listed[0].ID != created.ID || listed[0].PartnerID != partnerID {
			t.Fatalf("saved plan is missing for user %d: %+v", userID, listed)
		}
	}
	var confirmed plans.View
	call(partnerID, http.MethodPatch, fmt.Sprintf("/plans/%d", created.ID),
		plans.Change{Action: plans.Accept, Revision: created.Revision}, http.StatusOK, &confirmed)
	if confirmed.ID != created.ID || confirmed.Status != plans.Confirmed {
		t.Fatalf("the unlinked partner did not confirm the plan: %+v", confirmed)
	}
}
