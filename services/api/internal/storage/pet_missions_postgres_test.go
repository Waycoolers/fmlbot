package storage

import (
	"net/http"
	"net/http/httptest"
	"slices"
	"testing"
	"time"

	"github.com/Waycoolers/fmlbot/services/api/internal/domain"
	"github.com/jmoiron/sqlx"
)

type petMissionTestBody struct {
	Pair      domain.PetPair          `json:"pair"`
	Day       string                  `json:"day"`
	Turn      int                     `json:"turn"`
	VariantID string                  `json:"variant_id,omitempty"`
	Answer    domain.PetMissionAnswer `json:"answer"`
}

func testDailyPetMissions(t *testing.T, db *sqlx.DB, accounts [2]petTestClient, pairs [2]domain.PetPair, path string, petID int64, now *time.Time) {
	t.Helper()
	play := func(i int, day string, turn int, answer domain.PetMissionAnswer) *httptest.ResponseRecorder {
		return accounts[i].call(http.MethodPost, path+"/mission/turns", petMissionTestBody{
			Pair: pairs[i], Day: day, Turn: turn, Answer: answer,
		})
	}
	read := func(i int, balance int64) *domain.Pet {
		t.Helper()
		return assertHatchedPet(t, readPetWithLegacyCare(t, accounts[i].call(http.MethodGet, "/pet", nil), false), balance)
	}
	*now = now.Add(time.Second)
	day, _ := currentPetDay(*now)
	for i, account := range accounts {
		for _, requestedDay := range []string{"2026-11-27", day} {
			assertPetTestError(t, account.call(http.MethodPost, path+"/care", petTestBody{
				Pair: pairs[i], Action: domain.PetFeed, Day: requestedDay,
			}), http.StatusConflict, "mission_required")
		}
		pet := read(i, 40)
		assertPetTestItem(t, pet, "ball", 120, true, false)
		mission := pet.Mission
		assertMissionPhase(t, mission, 1, true, 0)
		if mission.Type != domain.PetMissionDinner || mission.VariantID != "garden_v1" || mission.Day != "2026-11-28" ||
			mission.ResetsAt.Format(time.RFC3339) != "2026-11-29T00:00:00+03:00" || mission.Dinner == nil || mission.Lullaby != nil ||
			len(mission.Dinner.Recipes) != 2 || mission.Dinner.ToppingHint != "" || pet.Care.StarsEarned != 0 {
			t.Fatalf("incorrect dinner or legacy state at midnight: %+v / %+v", mission, pet.Care)
		}
		if pet.Care.MyActions == nil || pet.Care.PartnerActions == nil ||
			len(pet.Care.MyActions)+len(pet.Care.PartnerActions) != 0 {
			t.Fatalf("pet.care must keep its empty arrays after midnight: %+v", pet.Care)
		}
	}
	assertPetHTTPStatus(t, (petTestClient{api: accounts[0].api}).call(http.MethodPost, path+"/mission/turns", nil), http.StatusUnauthorized)
	assertPetTestError(t, play(1, day, 2, domain.PetMissionAnswer{ToppingIngredientID: "dill"}), http.StatusConflict, "mission_turn_unavailable")
	assertPetTestError(t, play(0, day, 1, domain.PetMissionAnswer{
		RecipeID: "garden_salad", BaseIngredientIDs: []string{"tomato", "tomato"},
	}), http.StatusUnprocessableEntity, "mission_wrong_answer")
	assertMissionPhase(t, read(0, 40).Mission, 1, true, 0)
	var count int
	if err := db.Get(&count, `SELECT count(*) FROM couple_pet_missions WHERE pet_id = $1`, petID); err != nil || count != 0 {
		t.Fatalf("read or rejected answer created mission progress: count = %d, error = %v", count, err)
	}
	opening := domain.PetMissionAnswer{RecipeID: "garden_salad", BaseIngredientIDs: []string{"cucumber", "tomato"}}
	winner := -1
	for i, response := range parallelPetRequests(2, func(i int) *httptest.ResponseRecorder { return play(i, day, 1, opening) }) {
		if response.Code == http.StatusConflict {
			assertPetTestError(t, response, http.StatusConflict, "mission_turn_taken")
			continue
		}
		if winner != -1 {
			t.Fatal("both first moves were accepted")
		}
		winner = i
		assertMissionAward(t, response, 50, 1, 10, 0)
	}
	if winner == -1 {
		t.Fatal("neither first move was accepted")
	}
	partner := 1 - winner
	modern := readPetTestState(t, accounts[partner].call(http.MethodGet, "/pet?contract=3", nil)).Pet.Mission
	if modern.VariantID != "garden_v1" || modern.Dinner.Compose != nil || !modern.CanPlay {
		t.Fatalf("v3 did not preserve the started legacy dinner: %+v", modern)
	}
	for i := range accounts {
		mission := read(i, 50).Mission
		assertMissionPhase(t, mission, 2, i == partner, 10)
		if mission.VariantID != "garden_v1" || !mission.Turns[0].Answer.Matches(opening) || mission.Turns[0].ByMe != (i == winner) ||
			(mission.Dinner.ToppingHint != "") != (i == partner) {
			t.Fatalf("first move or viewer-specific hint did not restore: %+v", mission)
		}
	}
	assertMissionAward(t, play(winner, day, 1, domain.PetMissionAnswer{
		RecipeID: "garden_salad", BaseIngredientIDs: []string{"tomato", "cucumber"},
	}), 50, 1, 0, 0)
	assertPetTestError(t, play(winner, day, 1, domain.PetMissionAnswer{
		RecipeID: "fruit_salad", BaseIngredientIDs: []string{"apple", "pear"},
	}), http.StatusConflict, "mission_turn_taken")
	dill := domain.PetMissionAnswer{ToppingIngredientID: "dill"}
	assertPetTestError(t, play(winner, day, 2, dill), http.StatusConflict, "mission_turn_unavailable")
	assertPetTestError(t, play(partner, day, 2, domain.PetMissionAnswer{ToppingIngredientID: "mint"}), http.StatusUnprocessableEntity, "mission_wrong_answer")
	assertMissionPhase(t, read(partner, 50).Mission, 2, true, 10)
	*now = now.Add(3 * time.Hour)
	var moveStars, completionStars int
	for _, response := range parallelPetRequests(12, func(i int) *httptest.ResponseRecorder {
		if i%2 == 0 {
			return play(partner, day, 2, dill)
		}
		return accounts[partner].call(http.MethodPost, path+"/mission/turns?contract=3", petMissionTestBody{
			Pair: pairs[partner], Day: day, Turn: 2, VariantID: modern.VariantID, Answer: dill,
		})
	}) {
		state := readPetTestState(t, response)
		pet := assertHatchedPet(t, state, 80)
		assertMissionPhase(t, pet.Mission, 0, false, 40)
		if state.MissionResult == nil || state.MissionResult.Turn != 2 {
			t.Fatalf("missing second move result: %+v", state.MissionResult)
		}
		moveStars += state.MissionResult.StarsAwarded
		completionStars += state.MissionResult.CompletionStarsAwarded
	}
	if moveStars != 30 || completionStars != 20 {
		t.Fatalf("dinner final move totals = %d, including %d completion stars", moveStars, completionStars)
	}
	completed := assertMissionAward(t, play(winner, day, 1, opening), 80, 1, 0, 0)
	assertMissionPhase(t, completed, 0, false, 40)
	if completed.Turns[1].ByMe || !completed.Turns[1].Answer.Matches(dill) {
		t.Fatalf("completion did not restore partner's topping: %+v", completed.Turns)
	}
	t.Log("dinner: one of two concurrent openings accepted, wrong answers retryable, 12 final submissions awarded 30 total")

	wantDay := day
	*now = now.AddDate(0, 0, 1)
	day, _ = currentPetDay(*now)
	assertPetTestError(t, play(partner, wantDay, 2, dill), http.StatusConflict, "mission_day_changed")
	for i, account := range accounts {
		assertPetTestError(t, account.call(http.MethodPost, path+"/care", petTestBody{
			Pair: pairs[i], Action: domain.PetFeed, Day: day,
		}), http.StatusConflict, "mission_required")
		pet := read(i, 80)
		if pet.Mission != nil || !slices.ContainsFunc(pet.Home.Offers, func(offer domain.PetOffer) bool {
			return offer.Kind == domain.PetStory && offer.Day == day && offer.Available
		}) {
			t.Fatalf("expected a new story on %s: mission=%+v, offers=%+v", day, pet.Mission, pet.Home.Offers)
		}
	}
	t.Log("legacy care flag: true for both partners before Moscow midnight, false with 409 on ordinary dinner and story days")
	assertPetTestError(t, play(0, day, 1, domain.PetMissionAnswer{Notes: []string{"c5", "d5", "c5", "g5"}}), http.StatusConflict, "pet_offer_changed")

}

func assertMissionPhase(t *testing.T, mission *domain.PetMission, turn int, canPlay bool, earned int) {
	t.Helper()
	if mission == nil || mission.CanPlay != canPlay || mission.StarsEarned != earned || mission.DailyMax != 40 ||
		mission.TurnReward != 10 || mission.CompletionReward != 20 || mission.Completed != (turn == 0) {
		t.Fatalf("unexpected mission phase: %+v", mission)
	}
	if turn == 0 {
		if mission.CurrentTurn != nil || len(mission.Turns) != 2 {
			t.Fatalf("invalid completed mission: %+v", mission)
		}
	} else if mission.CurrentTurn == nil || *mission.CurrentTurn != turn || mission.Turns == nil || len(mission.Turns) != turn-1 {
		t.Fatalf("expected turn %d, got %+v", turn, mission)
	}
}

func assertMissionAward(t *testing.T, response *httptest.ResponseRecorder, balance int64, turn, stars, completion int) *domain.PetMission {
	t.Helper()
	state := readPetTestState(t, response)
	pet := assertHatchedPet(t, state, balance)
	want := domain.PetMissionResult{Turn: turn, StarsAwarded: stars, CompletionStarsAwarded: completion}
	if state.MissionResult == nil || *state.MissionResult != want {
		t.Fatalf("expected mission award %+v, got %+v", want, state.MissionResult)
	}
	return pet.Mission
}
