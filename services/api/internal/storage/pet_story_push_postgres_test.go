package storage

import (
	"context"
	"database/sql"
	"encoding/json"
	"errors"
	"fmt"
	"net"
	"net/http"
	"net/http/httptest"
	"reflect"
	"slices"
	"strings"
	"sync"
	"testing"
	"time"

	aiclient "github.com/Waycoolers/fmlbot/services/api/internal/clients/ai"
	"github.com/Waycoolers/fmlbot/services/api/internal/config"
	"github.com/Waycoolers/fmlbot/services/api/internal/domain"
	"github.com/Waycoolers/fmlbot/services/api/internal/usecases"
	"github.com/jmoiron/sqlx"
)

type petStoryPushSenderFunc func(context.Context, string, domain.PetStoryPush) error

func (f petStoryPushSenderFunc) SendPetStoryReady(ctx context.Context, token string, push domain.PetStoryPush) error {
	return f(ctx, token, push)
}

func testPetStoryPush(t *testing.T, db *sqlx.DB, repo *petsRepo, accounts [2]petTestClient, pairs [2]domain.PetPair, petID int64, now *time.Time) {
	t.Helper()
	ctx := context.Background()
	api := petReleaseAPI{t: t, accounts: accounts, pairs: pairs, path: fmt.Sprintf("/pet/%d", petID)}
	const internalSecret = "local-story-push-test"
	story := domain.PetStoryText{Title: "Письмо из тестового стенда", Text: strings.TrimSpace(strings.Repeat("Лисёнок посмотрел в окно. ", 57))}
	var prompts []domain.PetStoryPrompt
	var promptMutex sync.Mutex
	aiHTTP := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodPost || r.URL.Path != "/api/v1/ai/pet-story" || r.Header.Get("X-Internal-Secret") != internalSecret {
			t.Error("unexpected internal AI request")
			w.WriteHeader(http.StatusUnauthorized)
			return
		}
		var prompt domain.PetStoryPrompt
		if err := json.NewDecoder(r.Body).Decode(&prompt); err != nil || len(prompt.Pairs) != 6 {
			t.Error("AI service did not receive six question-answer pairs")
			w.WriteHeader(http.StatusBadRequest)
			return
		}
		promptMutex.Lock()
		prompts = append(prompts, prompt)
		reject := len(prompts) == 2
		promptMutex.Unlock()
		if reject {
			w.WriteHeader(http.StatusBadGateway)
			return
		}
		_ = json.NewEncoder(w).Encode(story)
	}))
	defer aiHTTP.Close()
	addr := aiHTTP.Listener.Addr().(*net.TCPAddr)
	uc := usecases.New(&domain.Repos{Pets: repo}, aiclient.New(&config.AIConfig{Host: addr.IP.String(), Port: addr.Port, HTTPTimeout: 20}, []byte(internalSecret)), nil)
	must := func(err error) {
		t.Helper()
		if err != nil {
			t.Fatal(err)
		}
	}
	setToken := func(i int, token string) {
		t.Helper()
		assertPetHTTPStatus(t, accounts[i].call(http.MethodPost, "/users/fcm-token", map[string]string{"fcm_token": token}), http.StatusOK)
	}
	removeToken := func(i int, token string) {
		t.Helper()
		assertPetHTTPStatus(t, accounts[i].call(http.MethodDelete, "/users/fcm-token", map[string]string{"fcm_token": token}), http.StatusNoContent)
	}
	tokens := &fcmRepo{db: db}
	assertToken := func(i int, want string) {
		t.Helper()
		got, err := tokens.GetFCMToken(ctx, accounts[i].id)
		if (want == "" && !errors.Is(err, sql.ErrNoRows)) || got != want || (want != "" && err != nil) {
			t.Fatalf("unexpected token binding for account %d: token present=%t, error=%v", i, got != "", err)
		}
	}
	assertPetHTTPStatus(t, (petTestClient{api: accounts[0].api}).call(http.MethodDelete, "/users/fcm-token", map[string]string{"fcm_token": "test-token"}), http.StatusUnauthorized)
	assertPetHTTPStatus(t, accounts[0].call(http.MethodDelete, "/users/fcm-token", map[string]string{}), http.StatusBadRequest)
	setToken(0, "test-fcm-previous")
	setToken(0, "test-fcm-alpha")
	removeToken(0, "test-fcm-previous")
	assertToken(0, "test-fcm-alpha")
	setToken(1, "test-fcm-alpha")
	removeToken(0, "test-fcm-alpha")
	assertToken(0, "")
	assertToken(1, "test-fcm-alpha")
	setToken(1, "test-fcm-beta")
	setToken(0, "test-fcm-alpha")

	assertQueued := func(roundID int64, wanted int) {
		t.Helper()
		var count int
		must(db.Get(&count, `SELECT count(*) FROM pet_story_push_deliveries WHERE round_id=$1`, roundID))
		if count != wanted {
			t.Fatalf("round %d has %d push events, want %d", roundID, count, wanted)
		}
	}
	submit := func(balance int64) int64 {
		t.Helper()
		for {
			*now = now.AddDate(0, 0, 1)
			if domain.ScheduledPetMission(now.In(petTimeZone), true).Type == domain.PetMissionLullaby {
				break
			}
		}
		round := api.readStarted(0, api.offer(domain.PetStory))
		a := readPetTestState(t, api.turn(0, round.ID, 1, petAnswers(*round)))
		second := api.round(1, round.ID)
		if a.RoundResult.StarsAwarded != 10 || !second.CanPlay || len(second.Moves[0].Answers) != 0 {
			t.Fatal("first move reward, ownership or privacy changed")
		}
		answers := petAnswers(second)
		b := readPetTestState(t, api.turn(1, round.ID, 2, answers))
		if b.Round.Status != domain.PetRoundGenerating || b.RoundResult.StarsAwarded != 30 || b.Pet.Balance != balance {
			t.Fatalf("unexpected accepted second turn: %+v", b.Round)
		}
		duplicate := readPetTestState(t, api.turn(1, round.ID, 2, answers))
		if duplicate.RoundResult.StarsAwarded != 0 || duplicate.Pet.Balance != balance {
			t.Fatal("duplicate turn credited rewards")
		}
		for i := range accounts {
			view := api.round(i, round.ID)
			if view.Status != domain.PetRoundGenerating || len(view.Moves[1-i].Answers) != 0 || view.Result != nil {
				t.Fatal("partner's answers or story revealed before ready")
			}
		}
		assertQueued(round.ID, 0)
		return round.ID
	}
	assertReady := func(id, balance int64) int64 {
		t.Helper()
		var albumID int64
		for i, account := range accounts {
			view := api.round(i, id)
			if view.Status != domain.PetRoundReady || view.Result == nil || view.Result.Story == nil ||
				*view.Result.Story != story || len(view.Moves[0].Answers) != 3 || len(view.Moves[1].Answers) != 3 ||
				api.pet(i).Balance != balance {
				t.Fatalf("wrong persisted story or balance: %+v", view)
			}
			response := account.call(http.MethodGet, api.path+"/album", nil)
			assertPetHTTPStatus(t, response, http.StatusOK)
			page := decodePetBody[domain.PetAlbumPage](t, response)
			var count int
			for _, entry := range page.Entries {
				if entry.Kind == "story" && entry.RoundID != nil && *entry.RoundID == id {
					count++
					if entry.Title != story.Title || entry.Text != story.Text || (albumID != 0 && albumID != entry.ID) {
						t.Fatal("album did not return the same saved story and ID")
					}
					albumID = entry.ID
				}
			}
			if count != 1 {
				t.Fatalf("account %d sees %d entries for story %d", i, count, id)
			}
		}
		return albumID
	}
	firstRound := submit(40)
	must(uc.GeneratePetStories(ctx))
	albumID := assertReady(firstRound, 40)
	assertQueued(firstRound, 2)
	must(uc.GeneratePetStories(ctx))
	wrong := &domain.PetStoryText{Title: "Лишняя версия", Text: "Тест повторной записи."}
	must(repo.FinishPetStory(ctx, domain.PetStoryJob{RoundID: firstRound, Attempt: 1}, wrong, time.Now()))
	readPetTestState(t, api.write(0, http.MethodPost, fmt.Sprintf("/rounds/%d/generation/retry", firstRound), nil))
	assertReady(firstRound, 40)
	assertQueued(firstRound, 2)

	publishAt := time.Now().Add(time.Second)
	var lock sync.Mutex
	attempts := map[domain.PetStoryPush][]string{}
	recorder := petStoryPushSenderFunc(func(_ context.Context, token string, push domain.PetStoryPush) error {
		lock.Lock()
		defer lock.Unlock()
		attempts[push] = append(attempts[push], token)
		if push.RoundID == firstRound && push.RecipientID == accounts[0].id && len(attempts[push]) == 1 {
			return errors.New("test transport returned 503")
		}
		return nil
	})
	firstPush := domain.PetStoryPush{PetStoryPushKey: domain.PetStoryPushKey{RoundID: firstRound, RecipientID: accounts[0].id}, PetID: petID, AlbumEntryID: albumID}
	secondPush := firstPush
	secondPush.RecipientID = accounts[1].id
	must(uc.DeliverPetStoryPushes(ctx, publishAt, recorder))
	assertReady(firstRound, 40)
	must(uc.DeliverPetStoryPushes(ctx, publishAt.Add(10*time.Second), recorder))
	if len(attempts) != 2 || !slices.Equal(attempts[firstPush], []string{"test-fcm-alpha"}) || !slices.Equal(attempts[secondPush], []string{"test-fcm-beta"}) {
		t.Fatalf("initial sends or retry delay are wrong: %+v", attempts)
	}
	// Two workers may see the same due key before one of them processes it.
	responses := make(chan error, 2)
	for range 2 {
		go func() { responses <- uc.DeliverPetStoryPushes(ctx, publishAt.Add(time.Minute), recorder) }()
	}
	must(<-responses)
	must(<-responses)
	if !slices.Equal(attempts[firstPush], []string{"test-fcm-alpha", "test-fcm-alpha"}) ||
		!slices.Equal(attempts[secondPush], []string{"test-fcm-beta"}) || len(attempts) != 2 {
		t.Fatal("a concurrent worker duplicated or lost the retry")
	}
	t.Log("first generation reached ready over the Go HTTP AI client, two events, one temporary delivery failure retried with the same ID")

	retryRound := submit(80)
	must(uc.GeneratePetStories(ctx))
	for i := range accounts {
		view := api.round(i, retryRound)
		if view.Status != domain.PetRoundFailed || !view.CanRetryGeneration || view.Result != nil ||
			len(view.Moves[1-i].Answers) != 0 {
			t.Fatal("AI HTTP 502 did not retain a private, retryable story")
		}
	}
	assertQueued(retryRound, 0)
	for i := range accounts {
		state := readPetTestState(t, api.write(i, http.MethodPost, fmt.Sprintf("/rounds/%d/generation/retry", retryRound), nil))
		if state.Round.Status != domain.PetRoundGenerating || state.Pet.Balance != 80 {
			t.Fatal("generation retry changed the balance or failed to queue")
		}
	}
	removeToken(1, "test-fcm-beta")
	removeToken(1, "test-fcm-beta")
	must(uc.GeneratePetStories(ctx))
	retryAlbum := assertReady(retryRound, 80)
	assertQueued(retryRound, 2)
	must(uc.DeliverPetStoryPushes(ctx, time.Now().Add(time.Second), recorder))
	noTokenPush := domain.PetStoryPush{PetStoryPushKey: domain.PetStoryPushKey{RoundID: retryRound, RecipientID: accounts[1].id}, PetID: petID, AlbumEntryID: retryAlbum}
	registeredPush := noTokenPush
	registeredPush.RecipientID = accounts[0].id
	if len(attempts) != 3 || len(attempts[noTokenPush]) != 0 || !slices.Equal(attempts[registeredPush], []string{"test-fcm-alpha"}) {
		t.Fatal("delivery without a device sent a push or prevented the partner's delivery")
	}
	assertReady(retryRound, 80)
	promptMutex.Lock()
	samePrompt := len(prompts) == 3 && reflect.DeepEqual(prompts[1], prompts[2])
	promptMutex.Unlock()
	if !samePrompt {
		t.Fatal("real HTTP retry did not use the same six accepted pairs")
	}
	t.Log("AI HTTP 502 then ready on retry, answers stayed private until ready, no token skipped, album and rewards preserved")

	ready := submit(120)
	must(uc.GeneratePetStories(ctx))
	assertQueued(ready, 2)
	pending, err := repo.DuePetStoryPushes(ctx, time.Now().Add(time.Second))
	must(err)
	if len(pending) != 2 || pending[0].RoundID != ready || pending[1].RoundID != ready {
		t.Fatalf("unexpected pending delivery keys: %+v", pending)
	}
	unlinked := submit(160)
	claimedAt := time.Now()
	claimed, found, err := repo.ClaimPetStory(ctx, claimedAt)
	must(err)
	if !found || claimed.RoundID != unlinked {
		t.Fatal("expected generation job for the about-to-unlink pair")
	}
	if _, duplicate, err := repo.ClaimPetStory(ctx, claimedAt.Add(domain.PetStoryTimeout)); err != nil || duplicate {
		t.Fatalf("generation job reclaimed before its worker could save the result: duplicate=%v err=%v", duplicate, err)
	}
	assertPetHTTPStatus(t, accounts[0].call(http.MethodPatch, fmt.Sprintf("/users/unpair?pair_version=%d", pairs[0].Version), nil), http.StatusOK)
	must(repo.FinishPetStory(ctx, claimed, &story, time.Now()))
	assertQueued(unlinked, 0)
	assertQueued(ready, 0)
	for _, key := range pending {
		must(repo.DeliverPetStoryPush(ctx, key, time.Now().Add(time.Second), func(context.Context, string, domain.PetStoryPush) error {
			t.Error("old pair received a push after unlinking")
			return nil
		}))
	}
	t.Log("unlink invalidates a previously listed push and prevents an in-flight generation from enqueuing events")
}
