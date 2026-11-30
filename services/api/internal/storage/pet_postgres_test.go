package storage

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"os"
	"slices"
	"testing"
	"time"

	"github.com/Waycoolers/fmlbot/pkg/middlewares"
	"github.com/Waycoolers/fmlbot/services/api/internal/domain"
	"github.com/Waycoolers/fmlbot/services/api/internal/handlers"
	"github.com/Waycoolers/fmlbot/services/api/internal/usecases"
	"github.com/golang-jwt/jwt/v5"
	"github.com/jmoiron/sqlx"
)

func TestPetDayChangesAtMoscowMidnight(t *testing.T) {
	midnightUTC := time.Date(2026, 11, 27, 21, 0, 0, 0, time.UTC)
	day, next := currentPetDay(midnightUTC.Add(-time.Nanosecond))
	if day != "2026-11-27" || !next.Equal(midnightUTC) {
		t.Fatalf("before midnight: day = %s, next reset = %s", day, next)
	}
	day, next = currentPetDay(midnightUTC)
	if day != "2026-11-28" || !next.Equal(midnightUTC.AddDate(0, 0, 1)) {
		t.Fatalf("at midnight: day = %s, next reset = %s", day, next)
	}
}

func TestPostgresPetAPI(t *testing.T) {
	dsn := os.Getenv("FMLBOT_TEST_PET_POSTGRES")
	if dsn == "" {
		t.Skip("set FMLBOT_TEST_PET_POSTGRES to a fresh disposable database")
	}
	db, err := sqlx.Connect("postgres", dsn)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = db.Close() })
	db.SetMaxOpenConns(12)
	var schemaExists bool
	if err := db.Get(&schemaExists, `SELECT to_regclass('public.users') IS NOT NULL`); err != nil || schemaExists {
		t.Fatalf("test requires a fresh database: users table exists = %v, error = %v", schemaExists, err)
	}
	if err := (&Storage{db: db}).Migrate(); err != nil {
		t.Fatal(err)
	}

	now := time.Date(2026, 11, 26, 20, 55, 0, 0, time.UTC)
	repo := &petsRepo{db: db, now: func() time.Time { return now }}
	model := &petTestStoryModel{}
	uc := usecases.New(&domain.Repos{Users: &usersRepo{db: db}, Pets: repo, FCM: &fcmRepo{db: db}}, model, nil)
	h := handlers.New(uc, nil)
	mux := http.NewServeMux()
	h.RegisterPetRoutes(mux)
	h.RegisterAvatarRoutes(mux)
	h.RegisterFCMRoutes(mux)
	mux.HandleFunc("GET /users/me", h.GetMe)
	mux.HandleFunc("GET /users/partner", h.GetPartner)
	mux.HandleFunc("POST /auth/register", h.Register)
	mux.HandleFunc("POST /users/pair", h.AddPartners)
	mux.HandleFunc("POST /users/pair/requests/{id}/accept", h.AcceptPartnerRequest)
	mux.HandleFunc("PATCH /users/unpair", h.DeletePartners)
	jwtSecret := []byte("pet-api-test-jwt-secret")
	const internalSecret = "pet-api-test-internal-secret"
	api := middlewares.Middleware(jwtSecret, "POST /auth/register")(mux)
	api = middlewares.InternalAuthMiddlewareWithPrivatePaths(internalSecret, "POST /auth/register")(api)

	var accounts [2]petTestClient
	for i, username := range []string{"pet_alpha", "pet_beta"} {
		id := int64(101 + i)
		body, err := json.Marshal(map[string]any{"user_id": id, "username": username, "password": "PetTestOnly123!"})
		if err != nil {
			t.Fatal(err)
		}
		req := httptest.NewRequest(http.MethodPost, "/auth/register", bytes.NewReader(body))
		req.Header.Set("X-Internal-Secret", internalSecret)
		response := httptest.NewRecorder()
		api.ServeHTTP(response, req)
		assertPetHTTPStatus(t, response, http.StatusCreated)
		token, err := jwt.NewWithClaims(jwt.SigningMethodHS256, jwt.MapClaims{
			"user_id": id,
			"exp":     time.Now().Add(time.Hour).Unix(),
		}).SignedString(jwtSecret)
		if err != nil {
			t.Fatal(err)
		}
		accounts[i] = petTestClient{api: api, id: id, token: token}
	}
	a, b := accounts[0], accounts[1]
	connect := func() int64 {
		t.Helper()
		var result struct {
			RequestID int64 `json:"request_id"`
		}
		response := a.call(http.MethodPost, "/users/pair", map[string]int64{"partner_id": b.id})
		assertPetHTTPStatus(t, response, http.StatusAccepted)
		if err := json.Unmarshal(response.Body.Bytes(), &result); err != nil || result.RequestID <= 0 {
			t.Fatalf("pair request: %s (%v)", response.Body, err)
		}
		path := fmt.Sprintf("/users/pair/requests/%d/accept", result.RequestID)
		assertPetHTTPStatus(t, b.call(http.MethodPost, path, nil), http.StatusOK)
		return result.RequestID
	}
	assertUnpaired := func(client petTestClient) {
		t.Helper()
		state := readPetTestState(t, client.call(http.MethodGet, "/pet", nil))
		if state.Status != domain.PetUnpaired || state.Pair != nil || state.Pet != nil {
			t.Fatalf("expected no active pair, got %+v", state)
		}
	}
	assertPetHTTPStatus(t, (petTestClient{api: api}).call(http.MethodGet, "/pet", nil), http.StatusUnauthorized)
	assertUnpaired(a)
	assertUnpaired(b)
	connect()
	// Simulate a pair created before pair_version was recorded, and an incomplete link.
	if _, err := db.Exec(`UPDATE users SET pair_version = 0, partner_id = 0 WHERE user_id = $1`, b.id); err != nil {
		t.Fatal(err)
	}
	assertUnpaired(a)
	assertUnpaired(b)
	aPair := domain.PetPair{PartnerID: b.id, Version: 0}
	bPair := domain.PetPair{PartnerID: a.id, Version: 0}
	assertPetTestError(t, a.call(http.MethodPost, "/pet", petTestBody{Pair: aPair}), http.StatusConflict, "pair_changed")
	if _, err := db.Exec(`UPDATE users SET partner_id = $1 WHERE user_id = $2`, a.id, b.id); err != nil {
		t.Fatal(err)
	}
	assertUnpaired(a) // Membership is reciprocal here, but the versions differ.
	assertUnpaired(b)
	if _, err := db.Exec(`UPDATE users SET pair_version = 0 WHERE user_id = $1`, a.id); err != nil {
		t.Fatal(err)
	}
	for _, client := range accounts {
		state := readPetTestState(t, client.call(http.MethodGet, "/pet", nil))
		if state.Status != domain.PetEmpty || state.Pet != nil || state.Pair == nil || state.Pair.Version != 0 {
			t.Fatalf("expected empty legacy pair, got %+v", state)
		}
	}
	var count int
	if err := db.Get(&count, `SELECT count(*) FROM couple_pets`); err != nil || count != 0 {
		t.Fatalf("GET created a pet: count = %d, error = %v", count, err)
	}
	assertPetTestError(t, a.call(http.MethodPost, "/pet", map[string]any{"pair": map[string]int64{"partner_id": b.id}}), http.StatusBadRequest, "bad_request")
	pairs := [2]domain.PetPair{aPair, bPair}
	var petID int64
	for _, response := range parallelPetRequests(16, func(i int) *httptest.ResponseRecorder {
		return accounts[i%2].call(http.MethodPost, "/pet", petTestBody{Pair: pairs[i%2]})
	}) {
		state := readPetTestState(t, response)
		assertPetEgg(t, state, 0, false, false)
		if petID != 0 && state.Pet.ID != petID {
			t.Fatal("concurrent starts created multiple eggs")
		}
		petID = state.Pet.ID
	}
	path := fmt.Sprintf("/pet/%d", petID)
	do := func(i int, method, suffix string, update petTestBody) *httptest.ResponseRecorder {
		update.Pair = pairs[i]
		return accounts[i].call(method, path+suffix, update)
	}
	assertPetTestError(t, do(0, http.MethodPost, "/hatch-seen", petTestBody{}), http.StatusConflict, "pet_not_hatched")
	assertPetTestError(t, do(1, http.MethodPost, "/care", petTestBody{Action: domain.PetFeed, Day: "2026-11-26"}), http.StatusConflict, "pet_not_hatched")
	assertPetTestError(t, b.call(http.MethodPost, path+"/mission/turns", petMissionTestBody{
		Pair: bPair, Day: "2026-11-26", Turn: 1, Answer: domain.PetMissionAnswer{Notes: []string{"c5", "d5", "c5", "g5"}},
	}), http.StatusConflict, "pet_not_hatched")
	assertPetTestError(t, do(1, http.MethodPost, "/purchases", petTestBody{ItemID: "ball"}), http.StatusConflict, "pet_not_hatched")
	assertPetTestError(t, do(0, http.MethodPatch, "/name", petTestBody{Name: "Рыжик"}), http.StatusConflict, "pet_not_hatched")
	for _, response := range parallelPetRequests(8, func(_ int) *httptest.ResponseRecorder {
		return do(0, http.MethodPost, "/warm", petTestBody{})
	}) {
		assertPetEgg(t, readPetTestState(t, response), 1, true, false)
	}
	assertPetEgg(t, readPetTestState(t, b.call(http.MethodGet, "/pet", nil)), 1, false, true)
	now = time.Date(2026, 11, 27, 20, 59, 59, 0, time.UTC)
	var species string
	for _, response := range parallelPetRequests(8, func(_ int) *httptest.ResponseRecorder {
		return do(1, http.MethodPost, "/warm", petTestBody{})
	}) {
		pet := assertHatchedPet(t, readPetTestState(t, response), 0)
		if pet.Hatch.Seen || (species != "" && species != pet.Hatch.Species) || pet.Hatch.Species != "fox" || pet.Hatch.Appearance != "purple_fox" {
			t.Fatalf("invalid hatch state: %+v", pet.Hatch)
		}
		species = pet.Hatch.Species
	}
	pet := assertHatchedPet(t, readPetTestState(t, do(0, http.MethodPost, "/hatch-seen", petTestBody{})), 0)
	if !pet.Hatch.Seen || pet.Hatch.Species != species || pet.Hatch.Name != nil || pet.Care.Day != "2026-11-27" ||
		pet.Care.ResetsAt.Format(time.RFC3339) != "2026-11-28T00:00:00+03:00" {
		t.Fatalf("invalid view after hatch: %+v / %+v", pet.Hatch, pet.Care)
	}
	if pet := assertHatchedPet(t, readPetTestState(t, b.call(http.MethodGet, "/pet", nil)), 0); pet.Hatch.Seen || pet.Hatch.Species != species {
		t.Fatalf("partner inherited the hatch view or has a different species: %+v", pet.Hatch)
	}
	for range 2 {
		if pet := assertHatchedPet(t, readPetTestState(t, do(1, http.MethodPost, "/hatch-seen", petTestBody{})), 0); !pet.Hatch.Seen {
			t.Fatal("hatch view did not persist")
		}
	}
	assertPetTestError(t, do(0, http.MethodPatch, "/name", petTestBody{Name: "   "}), http.StatusBadRequest, "invalid_name")
	assertPetTestError(t, do(0, http.MethodPost, "/purchases", petTestBody{ItemID: "invalid"}), http.StatusBadRequest, "bad_request")
	assertPetTestError(t, do(0, http.MethodPost, "/purchases", petTestBody{ItemID: "star_lamp"}), http.StatusConflict, "insufficient_stars")
	pet = assertHatchedPet(t, readPetTestState(t, do(0, http.MethodPatch, "/name", petTestBody{Name: "  Рыжик  "})), 0)
	if pet.Hatch.Name == nil || *pet.Hatch.Name != "Рыжик" {
		t.Fatalf("expected trimmed name, got %+v", pet.Hatch)
	}
	readPetTestState(t, do(1, http.MethodPatch, "/name", petTestBody{Name: "Искра"}))
	pet = assertHatchedPet(t, readPetTestState(t, a.call(http.MethodGet, "/pet", nil)), 0)
	if pet.Hatch.Name == nil || *pet.Hatch.Name != "Искра" {
		t.Fatalf("partner name change not shared: %+v", pet.Hatch)
	}

	// Simulate the first care reward earned before the mission API was deployed.
	day, _ := currentPetDay(now)
	if _, err := db.Exec(`UPDATE couple_pets SET balance=120 WHERE id=$1`, petID); err != nil {
		t.Fatal(err)
	}
	seedLegacyPetCare(t, db, petID, day)
	for _, client := range accounts {
		state := readPetWithLegacyCare(t, client.call(http.MethodGet, "/pet", nil), true)
		pet := assertHatchedPet(t, state, 125)
		if pet.Mission != nil || pet.Care.StarsEarned != 5 {
			t.Fatalf("an existing care reward should keep the old mode active: %+v", pet)
		}
	}
	assertPetTestError(t, do(1, http.MethodPost, "/care", petTestBody{Action: domain.PetFeed, Day: "2026-11-26"}), http.StatusConflict, "care_day_changed")
	assertPetTestError(t, b.call(http.MethodPost, path+"/mission/turns", petMissionTestBody{
		Pair: bPair, Day: day, Turn: 1, Answer: domain.PetMissionAnswer{Notes: []string{"c5", "d5", "c5", "g5"}},
	}), http.StatusConflict, "legacy_care_active")
	// Repeating all six actions leaves just five individual rewards and one bonus to award.
	actions := []domain.PetCareAction{domain.PetFeed, domain.PetPlay, domain.PetStroke}
	var individual, bonus int
	for _, response := range parallelPetRequests(24, func(i int) *httptest.ResponseRecorder {
		return do(i%2, http.MethodPost, "/care", petTestBody{Action: actions[(i/2)%len(actions)], Day: day})
	}) {
		result := readPetWithLegacyCare(t, response, true).CareResult
		if result == nil || !slices.Contains(actions, result.Action) {
			t.Fatalf("missing or invalid care result: %+v", result)
		}
		individual += result.StarsAwarded
		bonus += result.BonusStarsAwarded
	}
	if individual != 25 || bonus != 10 {
		t.Fatalf("care award totals after one preexisting action = %d + %d", individual, bonus)
	}
	for _, client := range accounts {
		pet = assertHatchedPet(t, readPetTestState(t, client.call(http.MethodGet, "/pet", nil)), 160)
		if !slices.Equal(pet.Care.MyActions, actions) || !slices.Equal(pet.Care.PartnerActions, actions) ||
			!pet.Care.BonusAwarded || pet.Care.StarsEarned != 40 || pet.Care.DailyMax != 40 {
			t.Fatalf("invalid day totals: %+v", pet.Care)
		}
		assertPetTestItem(t, pet, "ball", 120, false, true)
		assertPetTestItem(t, pet, "bed", 200, false, false)
		assertPetTestItem(t, pet, "star_lamp", 320, false, false)
	}
	for _, response := range parallelPetRequests(12, func(i int) *httptest.ResponseRecorder {
		return do(i%2, http.MethodPost, "/purchases", petTestBody{ItemID: "ball"})
	}) {
		pet = assertHatchedPet(t, readPetTestState(t, response), 40)
		assertPetTestItem(t, pet, "ball", 120, true, false)
	}
	assertPetTestError(t, do(0, http.MethodPost, "/purchases", petTestBody{ItemID: "bed"}), http.StatusConflict, "insufficient_stars")
	assertPetTestError(t, do(0, http.MethodPost, "/rest", petTestBody{}), http.StatusConflict, "pet_bed_required")
	testDailyPetMissions(t, db, accounts, pairs, path, petID, &now)
	storyID := testPetReleaseAPI(t, db, uc, repo, model, accounts, pairs, path, &now)
	storyPath := fmt.Sprintf("%s/rounds/%d", path, storyID)
	avatarURL := testPetV3(t, db, accounts, pairs, path, petID, &now)

	assertPetHTTPStatus(t, b.call(http.MethodPatch, "/users/unpair?pair_version=0", nil), http.StatusOK)
	assertPetTestError(t, a.call(http.MethodGet, avatarURL, nil), http.StatusNotFound, "avatar_not_found")
	assertPetHTTPStatus(t, b.call(http.MethodGet, avatarURL, nil), http.StatusOK)
	assertUnpaired(a)
	assertUnpaired(b)
	assertPetTestError(t, do(0, http.MethodPost, "/warm", petTestBody{}), http.StatusConflict, "pair_changed")
	assertPetTestError(t, a.call(http.MethodGet, storyPath, nil), http.StatusConflict, "pair_changed")
	version := connect()
	assertPetTestError(t, a.call(http.MethodPost, "/pet", petTestBody{Pair: aPair}), http.StatusConflict, "pair_changed")
	assertPetTestError(t, do(1, http.MethodPost, "/purchases", petTestBody{ItemID: "ball"}), http.StatusConflict, "pair_changed")
	day, _ = currentPetDay(now)
	staleMission := petMissionTestBody{Pair: aPair, Day: day, Turn: 1, Answer: domain.PetMissionAnswer{Notes: []string{"c5", "d5", "c5", "g5"}}}
	assertPetTestError(t, a.call(http.MethodPost, path+"/mission/turns", staleMission), http.StatusConflict, "pair_changed")
	state := readPetTestState(t, a.call(http.MethodGet, "/pet", nil))
	if state.Status != domain.PetEmpty || state.Pet != nil || state.Pair == nil || state.Pair.Version != version {
		t.Fatalf("recreated pair had a pet from the previous pair: %+v", state)
	}
	newPet := readPetTestState(t, a.call(http.MethodPost, "/pet", petTestBody{Pair: *state.Pair}))
	assertPetEgg(t, newPet, 0, false, false)
	if newPet.Pet.ID == petID || newPet.Pet.Balance != 0 {
		t.Fatalf("new pair reused the prior pet: %+v", newPet.Pet)
	}
	assertPetTestError(t, a.call(http.MethodPost, path+"/warm", petTestBody{Pair: *state.Pair}), http.StatusConflict, "pet_changed")
	staleMission.Pair = *state.Pair
	assertPetTestError(t, a.call(http.MethodPost, path+"/mission/turns", staleMission), http.StatusConflict, "pet_changed")
	assertPetTestError(t, b.call(http.MethodGet, storyPath, nil), http.StatusConflict, "pet_changed")
	newWarmPath := fmt.Sprintf("/pet/%d/warm", newPet.Pet.ID)
	for _, response := range parallelPetRequests(2, func(i int) *httptest.ResponseRecorder {
		pair := domain.PetPair{PartnerID: accounts[1-i].id, Version: version}
		return accounts[i].call(http.MethodPost, newWarmPath, petTestBody{Pair: pair})
	}) {
		readPetTestState(t, response)
	}
	newSpecies := assertHatchedPet(t, readPetTestState(t, a.call(http.MethodGet, "/pet", nil)), 0).Hatch.Species
	if pet := assertHatchedPet(t, readPetTestState(t, b.call(http.MethodGet, "/pet", nil)), 0); pet.Hatch.Species != newSpecies {
		t.Fatal("simultaneous warm requests did not produce a shared species")
	}
	for _, table := range []string{"couple_pets", "couple_pet_care", "couple_pet_purchases", "couple_pet_missions", "couple_pet_rounds", "couple_pet_strokes", "couple_pet_activities", "couple_pet_album", "couple_pet_seen_cards"} {
		idColumn := "pet_id"
		if table == "couple_pets" {
			idColumn = "id"
		}
		if err := db.Get(&count, "SELECT count(*) FROM "+table+" WHERE "+idColumn+" = $1", petID); err != nil || count != 0 {
			t.Fatalf("unlink left old data in %s: count = %d, error = %v", table, count, err)
		}
	}
	newPairs := [2]domain.PetPair{{PartnerID: b.id, Version: version}, {PartnerID: a.id, Version: version}}
	t.Run("story_push", func(t *testing.T) {
		testPetStoryPush(t, db, repo, accounts, newPairs, newPet.Pet.ID, &now)
	})
}

func seedLegacyPetCare(t *testing.T, db *sqlx.DB, petID int64, day string) {
	t.Helper()
	ctx := context.Background()
	tx, err := db.BeginTxx(ctx, nil)
	if err != nil {
		t.Fatal(err)
	}
	defer tx.Rollback()
	if _, err := recordPetCare(ctx, tx, &petRow{ID: petID}, true, day, domain.PetFeed); err != nil {
		t.Fatal(err)
	}
	if err := tx.Commit(); err != nil {
		t.Fatal(err)
	}
}

func readPetWithLegacyCare(t *testing.T, response *httptest.ResponseRecorder, want bool) domain.PetState {
	t.Helper()
	state := readPetTestState(t, response)
	payload := decodePetBody[struct {
		Pet struct {
			Home struct {
				LegacyCareActive *bool `json:"legacy_care_active"`
			} `json:"home"`
		} `json:"pet"`
	}](t, response)
	flag := payload.Pet.Home.LegacyCareActive
	if flag == nil || *flag != want {
		t.Fatalf("pet.home.legacy_care_active must be the JSON boolean %t: %s", want, response.Body)
	}
	return state
}

type petTestBody struct {
	Pair   domain.PetPair       `json:"pair"`
	Action domain.PetCareAction `json:"action,omitempty"`
	Day    string               `json:"day,omitempty"`
	ItemID string               `json:"item_id,omitempty"`
	Name   string               `json:"name,omitempty"`
}

type petTestClient struct {
	api   http.Handler
	id    int64
	token string
}

func (c petTestClient) call(method, path string, body any) *httptest.ResponseRecorder {
	data, err := json.Marshal(body)
	if err != nil {
		panic(err)
	}
	request := httptest.NewRequest(method, path, bytes.NewReader(data))
	if c.token != "" {
		request.Header.Set("Authorization", "Bearer "+c.token)
	}
	request.Header.Set("Content-Type", "application/json")
	response := httptest.NewRecorder()
	c.api.ServeHTTP(response, request)
	return response
}

func parallelPetRequests(count int, call func(i int) *httptest.ResponseRecorder) []*httptest.ResponseRecorder {
	start := make(chan struct{})
	results := make([]chan *httptest.ResponseRecorder, count)
	for i := range results {
		results[i] = make(chan *httptest.ResponseRecorder, 1)
		go func() {
			<-start
			results[i] <- call(i)
		}()
	}
	close(start)
	responses := make([]*httptest.ResponseRecorder, count)
	for i, result := range results {
		responses[i] = <-result
	}
	return responses
}

func assertPetHTTPStatus(t *testing.T, response *httptest.ResponseRecorder, status int) {
	t.Helper()
	if response.Code != status {
		t.Fatalf("HTTP %d, want %d: %s", response.Code, status, response.Body)
	}
}

func assertPetTestError(t *testing.T, response *httptest.ResponseRecorder, status int, code string) {
	t.Helper()
	assertPetHTTPStatus(t, response, status)
	var body map[string]string
	if err := json.Unmarshal(response.Body.Bytes(), &body); err != nil || body["code"] != code {
		t.Fatalf("error code should be %q, got %s (%v)", code, response.Body, err)
	}
}

func readPetTestState(t *testing.T, response *httptest.ResponseRecorder) domain.PetState {
	t.Helper()
	assertPetHTTPStatus(t, response, http.StatusOK)
	var state domain.PetState
	if err := json.Unmarshal(response.Body.Bytes(), &state); err != nil {
		t.Fatalf("invalid pet state: %s (%v)", response.Body, err)
	}
	return state
}

func assertPetEgg(t *testing.T, state domain.PetState, progress int, me, partner bool) {
	t.Helper()
	egg := domain.PetEggStatus{Progress: progress, Required: 2, WarmedByMe: me, WarmedByPartner: partner}
	if state.Status != domain.PetEgg || state.Pet == nil || state.Pet.ID <= 0 || state.Pet.Egg != egg || state.Pet.Hatch != nil {
		t.Fatalf("expected egg progress %+v, got %+v / %+v", egg, state, state.Pet)
	}
}

func assertHatchedPet(t *testing.T, state domain.PetState, balance int64) *domain.Pet {
	t.Helper()
	egg := domain.PetEggStatus{Progress: 2, Required: 2, WarmedByMe: true, WarmedByPartner: true}
	if state.Status != domain.PetHatched || state.Pet == nil || state.Pet.Egg != egg || state.Pet.Balance != balance ||
		state.Pet.Hatch == nil || state.Pet.Care == nil || len(state.Pet.Shop) != 3 {
		t.Fatalf("expected hatched pet with balance %d, got %+v / %+v", balance, state, state.Pet)
	}
	return state.Pet
}

func assertPetTestItem(t *testing.T, pet *domain.Pet, id string, price int64, bought, canBuy bool) {
	t.Helper()
	item := domain.PetItem{ID: id, Price: price, Purchased: bought, CanBuy: canBuy}
	if !slices.Contains(pet.Shop, item) {
		t.Fatalf("expected item %+v in %+v", item, pet.Shop)
	}
}
