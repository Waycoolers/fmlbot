package storage

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"net/http/httptest"
	"reflect"
	"slices"
	"testing"
	"time"

	"github.com/Waycoolers/fmlbot/services/api/internal/domain"
	"github.com/Waycoolers/fmlbot/services/api/internal/usecases"
	"github.com/jmoiron/sqlx"
)

type petTestStoryModel struct {
	domain.AIClient
	prompts []domain.PetStoryPrompt
	fail    bool
}

func (m *petTestStoryModel) GeneratePetStory(_ context.Context, prompt domain.PetStoryPrompt) (domain.PetStoryText, error) {
	m.prompts = append(m.prompts, prompt)
	if m.fail {
		return domain.PetStoryText{}, errors.New("model unavailable")
	}
	return domain.PetStoryText{Title: "Ночь в пекарне", Text: "Лисёнок нашёл у порога тёплую посылку. На площади всех ждал чай."}, nil
}

type petReleaseAPI struct {
	t        *testing.T
	accounts [2]petTestClient
	pairs    [2]domain.PetPair
	path     string
}

func (a petReleaseAPI) pet(i int) *domain.Pet {
	a.t.Helper()
	state := readPetTestState(a.t, a.accounts[i].call(http.MethodGet, "/pet", nil))
	if state.Pet == nil || state.Pet.Home == nil {
		a.t.Fatalf("missing pet home: %+v", state)
	}
	return state.Pet
}

func (a petReleaseAPI) offer(kind string) domain.PetOffer {
	a.t.Helper()
	for _, offer := range a.pet(0).Home.Offers {
		if offer.Kind == kind {
			return offer
		}
	}
	a.t.Fatalf("missing offer %s", kind)
	return domain.PetOffer{}
}

func (a petReleaseAPI) write(i int, method, suffix string, body map[string]any) *httptest.ResponseRecorder {
	payload := make(map[string]any, len(body)+1)
	for key, value := range body {
		payload[key] = value
	}
	payload["pair"] = a.pairs[i]
	return a.accounts[i].call(method, a.path+suffix, payload)
}

func (a petReleaseAPI) start(i int, offer domain.PetOffer) *httptest.ResponseRecorder {
	return a.write(i, http.MethodPost, "/rounds", map[string]any{
		"kind": offer.Kind, "day": offer.Day, "content_id": offer.ContentID, "content_version": offer.ContentVersion,
	})
}

func (a petReleaseAPI) turn(i int, id int64, turn int, answers []domain.PetRoundAnswer) *httptest.ResponseRecorder {
	return a.write(i, http.MethodPost, fmt.Sprintf("/rounds/%d/turns", id), map[string]any{"turn": turn, "answers": answers})
}

func (a petReleaseAPI) round(i int, id int64) domain.PetRoundView {
	a.t.Helper()
	resp := a.accounts[i].call(http.MethodGet, fmt.Sprintf("%s/rounds/%d", a.path, id), nil)
	assertPetHTTPStatus(a.t, resp, http.StatusOK)
	return decodePetBody[domain.PetRoundView](a.t, resp)
}

func (a petReleaseAPI) stroke(i int, day string) domain.PetStrokeStatus {
	a.t.Helper()
	return readPetWithLegacyCare(a.t, a.write(i, http.MethodPost, "/stroke", map[string]any{"day": day}), false).Pet.Home.Care
}

func (a petReleaseAPI) readStarted(i int, offer domain.PetOffer) *domain.PetRoundView {
	a.t.Helper()
	view := readPetTestState(a.t, a.start(i, offer)).Round
	if view == nil || view.ID <= 0 || !view.CanPlay || view.ContentVersion != offer.ContentVersion {
		a.t.Fatalf("missing or wrong started round: %+v", view)
	}
	return view
}

func decodePetBody[T any](t *testing.T, resp *httptest.ResponseRecorder) T {
	t.Helper()
	var value T
	if err := json.Unmarshal(resp.Body.Bytes(), &value); err != nil {
		t.Fatalf("invalid response %s: %v", resp.Body, err)
	}
	return value
}

func petAnswers(view domain.PetRoundView) []domain.PetRoundAnswer {
	answers := make([]domain.PetRoundAnswer, 0, len(view.Cards))
	for _, card := range view.Cards {
		answer := domain.PetRoundAnswer{CardID: card.ID, OptionID: card.Options[0].ID}
		if view.Mode == domain.PetQuizGuess {
			answer.GuessID = answer.OptionID
		}
		answers = append(answers, answer)
	}
	return answers
}

func testPetReleaseAPI(t *testing.T, db *sqlx.DB, uc *usecases.UseCase, repo *petsRepo, model *petTestStoryModel, accounts [2]petTestClient, pairs [2]domain.PetPair, path string, now *time.Time) int64 {
	t.Helper()
	api := petReleaseAPI{t: t, accounts: accounts, pairs: pairs, path: path}
	home := api.pet(0).Home
	if home.Growth.Age != domain.PetBaby || home.Growth.CareDays.Done != 1 || api.offer(domain.PetWalk).Available {
		t.Fatalf("invalid baby home: %+v", home)
	}
	assertPetTestError(t, api.start(0, domain.PetOffer{
		Kind: domain.PetQuiz, Day: home.Day, ContentID: "close_talk", ContentVersion: domain.PetContent.Version,
	}), http.StatusConflict, "pet_deck_locked")
	assertPetTestError(t, api.start(0, api.offer(domain.PetWalk)), http.StatusConflict, "pet_age_locked")

	evening := api.readStarted(0, api.offer(domain.PetQuiz))
	if evening.Mode != domain.PetQuizEvening {
		t.Fatalf("expected evening round, got %s", evening.Mode)
	}
	readPetTestState(t, api.turn(0, evening.ID, 1, petAnswers(*evening)))
	if len(api.round(1, evening.ID).Moves[0].Answers) != 0 {
		t.Fatal("evening mood revealed before the second submission")
	}
	day29 := home.Day
	storyOffer := api.offer(domain.PetStory)
	story := api.readStarted(0, storyOffer)
	answer := petAnswers(*story)
	answer[0].OptionID, answer[0].Text = "", "Лисёнок с фонариком"
	winner := -1
	for i, response := range parallelPetRequests(2, func(i int) *httptest.ResponseRecorder {
		return api.turn(i, story.ID, 1, answer)
	}) {
		if response.Code == http.StatusConflict {
			assertPetTestError(t, response, http.StatusConflict, "mission_turn_taken")
			continue
		}
		state := readPetTestState(t, response)
		if winner != -1 || state.RoundResult.StarsAwarded != 10 || state.Pet.Balance != 90 {
			t.Fatalf("concurrent story opening was credited more than once: %+v", state)
		}
		winner = i
	}
	if winner < 0 {
		t.Fatal("no story opening accepted")
	}
	partner := 1 - winner
	reordered := slices.Clone(answer)
	slices.Reverse(reordered)
	if state := readPetTestState(t, api.turn(winner, story.ID, 1, reordered)); state.RoundResult.StarsAwarded != 0 {
		t.Fatalf("story opening replay credited stars: %+v", state.RoundResult)
	}
	if got := api.stroke(0, day29); got.Completed || !got.StrokedByMe {
		t.Fatalf("unexpected care before midnight: %+v", got)
	}
	*now = home.ResetsAt
	day30, _ := currentPetDay(*now)
	if got := api.stroke(1, day30); got.Completed || got.StrokedByPartner {
		t.Fatalf("strokes on different dates completed one day: %+v", got)
	}
	for _, response := range parallelPetRequests(6, func(_ int) *httptest.ResponseRecorder {
		return api.write(0, http.MethodPost, "/stroke", map[string]any{"day": day30})
	}) {
		state := readPetWithLegacyCare(t, response, false)
		if !state.Pet.Home.Care.Completed || state.Pet.Home.Growth.CareDays.Done != 2 || state.Pet.Balance != 90 {
			t.Fatalf("duplicate stroke changed care days or balance: %+v", state.Pet.Home)
		}
	}
	assertPetTestError(t, api.start(0, storyOffer), http.StatusConflict, "pet_offer_changed")
	if api.offer("dinner").Day != day30 || !slices.ContainsFunc(api.pet(0).Home.Rounds, func(r domain.PetRoundSummary) bool { return r.ID == story.ID && r.Status == domain.PetRoundOpen }) {
		t.Fatal("the new dinner and the unfinished story are not both available")
	}
	assertPetTestError(t, api.start(0, api.offer(domain.PetQuiz)), http.StatusConflict, "pet_quiz_open")
	if !api.round(1, evening.ID).CanPlay {
		t.Fatal("yesterday's quiz lost the second turn")
	}
	state := readPetTestState(t, api.turn(1, evening.ID, 2, petAnswers(api.round(1, evening.ID))))
	if state.Round.Result == nil || state.Round.Result.PlanCard == nil || !state.Round.Result.PlanCard.Valid() ||
		state.Round.Result.PlanCard.Title != "Домашняя дегустация вслепую" {
		t.Fatalf("evening result cannot be used by plans: %+v", state.Round.Result)
	}

	// A new publication cannot change a started round or the partner's questions.
	version := domain.PetContent.Version
	domain.PetContent.Version++
	view := api.round(partner, story.ID)
	domain.PetContent.Version = version
	if view.ContentVersion != version || !view.CanPlay || len(view.Moves[0].Answers) != 0 || len(view.Cards) != 3 {
		t.Fatalf("wrong pinned or private story view: %+v", view)
	}
	second := petAnswers(view)
	expectedPrompt := domain.PetStoryPrompt{}
	for i, block := range [][]domain.PetCard{story.Cards, view.Cards} {
		for j, card := range block {
			saved := [][]domain.PetRoundAnswer{answer, second}[i][j]
			resolved := saved.Text
			if saved.OptionID != "" {
				resolved, _ = card.Option(saved.OptionID)
			}
			expectedPrompt.Pairs = append(expectedPrompt.Pairs, domain.PetStoryDetail{Question: card.Text, Answer: resolved})
		}
	}
	var newlyAwarded int
	for _, response := range parallelPetRequests(10, func(_ int) *httptest.ResponseRecorder {
		return api.turn(partner, story.ID, 2, second)
	}) {
		state := readPetTestState(t, response)
		newlyAwarded += state.RoundResult.StarsAwarded
		if state.Pet.Balance != 120 || state.Round.Status != domain.PetRoundGenerating || len(state.Round.Moves[0].Answers) != 0 {
			t.Fatalf("wrong pending story state: %+v", state.Round)
		}
	}
	if newlyAwarded != 30 {
		t.Fatalf("story completion credited %d stars", newlyAwarded)
	}
	ctx := context.Background()
	model.fail = true
	if err := uc.GeneratePetStories(ctx); err != nil {
		t.Fatal(err)
	}
	view = api.round(winner, story.ID)
	if view.Status != domain.PetRoundFailed || !view.CanRetryGeneration || len(view.Moves[1].Answers) != 0 {
		t.Fatalf("wrong failed story view: %+v", view)
	}
	for _, response := range parallelPetRequests(2, func(i int) *httptest.ResponseRecorder {
		return api.write(i, http.MethodPost, fmt.Sprintf("/rounds/%d/generation/retry", story.ID), nil)
	}) {
		if state := readPetTestState(t, response); state.Round.Status != domain.PetRoundGenerating || state.Pet.Balance != 120 {
			t.Fatalf("invalid story retry: %+v", state.Round)
		}
	}
	model.fail = false
	if err := uc.GeneratePetStories(ctx); err != nil {
		t.Fatal(err)
	}
	if len(model.prompts) != 2 || !reflect.DeepEqual(model.prompts[0], expectedPrompt) || !reflect.DeepEqual(model.prompts[1], expectedPrompt) {
		t.Fatalf("generation and retry did not use the same six question-answer pairs: %+v", model.prompts)
	}
	if err := repo.FinishPetStory(ctx, domain.PetStoryJob{RoundID: story.ID, Attempt: 2}, &domain.PetStoryText{Title: "Другая сказка", Text: "Лишний результат."}, *now); err != nil {
		t.Fatal(err)
	}
	for i := range accounts {
		view := api.round(i, story.ID)
		if view.Status != domain.PetRoundReady || view.Result == nil || view.Result.Story == nil || view.Result.Story.Title != "Ночь в пекарне" ||
			len(view.Moves[0].Answers) != 3 || len(view.Moves[1].Answers) != 3 {
			t.Fatalf("different or missing saved story: %+v", view)
		}
		modern := readPetTestState(t, accounts[i].call(http.MethodGet, "/pet?contract=3", nil)).Pet.Home
		if modern.LastStory == nil || modern.LastStory.RoundID != story.ID || modern.LastStory.Title != view.Result.Story.Title {
			t.Fatalf("the lamp cannot open the saved story: %+v", modern.LastStory)
		}
	}
	var stories int
	if err := db.Get(&stories, `SELECT count(*) FROM couple_pet_album WHERE round_id=$1 AND kind='story'`, story.ID); err != nil || stories != 1 {
		t.Fatalf("expected one saved story, got %d (%v)", stories, err)
	}
	t.Log("story: cross-midnight continuation, hidden partner answers, model failure, saved-input retry and one result")

	wave := api.readStarted(0, api.offer(domain.PetQuiz))
	waveAnswers := petAnswers(*wave)
	readPetTestState(t, api.turn(0, wave.ID, 1, waveAnswers))
	waveOther := petAnswers(api.round(1, wave.ID))
	skippedID := waveOther[0].CardID
	waveOther[0] = domain.PetRoundAnswer{CardID: skippedID, Skipped: true}
	readPetTestState(t, api.turn(1, wave.ID, 2, waveOther))
	for i := range accounts {
		result := api.round(i, wave.ID)
		score := result.Result.Quiz
		if score.Compared != 4 || score.Matches != 4 || len(result.Moves[0].Answers) != 0 ||
			slices.ContainsFunc(score.Cards, func(c domain.PetQuizPair) bool { return c.CardID == skippedID }) {
			t.Fatalf("skipped answer leaked or counted: %+v", result)
		}
	}
	*now = now.AddDate(0, 0, 1)
	day, _ := currentPetDay(*now)
	api.stroke(0, day)
	api.stroke(1, day)
	guess := api.readStarted(1, api.offer(domain.PetQuiz))
	for _, card := range guess.Cards {
		if slices.ContainsFunc(wave.Cards, func(c domain.PetCard) bool { return c.ID == card.ID }) {
			t.Fatalf("reused %s before exhausting fresh cards", card.ID)
		}
	}
	readPetTestState(t, api.turn(1, guess.ID, 1, petAnswers(*guess)))
	state = readPetTestState(t, api.turn(0, guess.ID, 2, petAnswers(api.round(0, guess.ID))))
	if score := state.Round.Result.Quiz; score.Compared != 5 || score.MyCorrect != 5 || score.PartnerCorrect != 5 {
		t.Fatalf("wrong guessing score: %+v", score)
	}
	testPetGrowthAndJourney(t, api, now)
	return story.ID
}

func testPetGrowthAndJourney(t *testing.T, api petReleaseAPI, now *time.Time) {
	t.Helper()
	growth := api.pet(0).Home.Growth
	if growth.Activities.Done < 4 || growth.CareDays.Done != 3 || growth.Age != domain.PetBaby {
		t.Fatalf("wrong pre-growth progress: %+v", growth)
	}
	*now = growth.GrowNotBefore.Add(-time.Second)
	if api.pet(0).Home.Growth.Age != domain.PetBaby {
		t.Fatal("pet grew before five full days")
	}
	*now = growth.GrowNotBefore
	got := api.pet(1).Home.Growth
	if got.Age != domain.PetGrown || got.Activities.Done != 0 || got.CareDays.Done != 0 || !got.GrownAt.Equal(*now) {
		t.Fatalf("time-only growth did not unlock on GET: %+v", got)
	}
	if !api.offer(domain.PetWalk).Available || api.offer(domain.PetLighthouse).Available {
		t.Fatal("grown pet did not unlock only the walk")
	}
	*now = now.Add(2 * time.Second)
	readPetTestState(t, api.write(0, http.MethodPatch, "/favorite", map[string]any{"activity_id": domain.PetQuizGuess}))
	for i := range 6 {
		day, _ := currentPetDay(*now)
		quiz := api.readStarted(0, api.offer(domain.PetQuiz))
		readPetTestState(t, api.turn(0, quiz.ID, 1, petAnswers(*quiz)))
		readPetTestState(t, api.turn(1, quiz.ID, 2, petAnswers(api.round(1, quiz.ID))))
		if i < 2 {
			completePetTestShort(t, api)
		}
		if i == 5 {
			break
		}
		api.stroke(0, day)
		if i == 4 {
			progress := api.pet(0).Home.Growth
			if progress.Age != domain.PetGrown || progress.Activities.Done != 7 || progress.CareDays.Done != 4 ||
				progress.Favorites.Mine != domain.PetQuizGuess || progress.Favorites.Partner != "" {
				t.Fatalf("wrong adulthood prerequisites: %+v", progress)
			}
		}
		*now = now.Add(time.Second)
		api.stroke(1, day)
		*now = now.AddDate(0, 0, 1)
	}
	progress := api.pet(0).Home.Growth
	if progress.Age != domain.PetGrown || progress.Activities.Done != 8 || progress.CareDays.Done != 5 || progress.WalkDone {
		t.Fatalf("the first walk must remain required for adulthood: %+v", progress)
	}
	walk := api.readStarted(0, api.offer(domain.PetWalk))
	readPetTestState(t, api.turn(0, walk.ID, 1, []domain.PetRoundAnswer{{CardID: "place", OptionID: "garden"}}))
	state := readPetTestState(t, api.turn(1, walk.ID, 2, []domain.PetRoundAnswer{{CardID: "signal", OptionID: "rustle"}}))
	if state.Round.Result.Outcome.ID != "wind_bell" || !state.Pet.Home.Growth.WalkDone {
		t.Fatalf("wrong walk ending or missing progress: %+v", state.Round.Result)
	}
	adult := api.pet(0)
	if adult.Home.Growth.Age != domain.PetAdult || adult.Home.Map != "route" || adult.Home.Growth.CareDays.Done != 5 ||
		!slices.ContainsFunc(adult.Home.Decks, func(deck domain.PetDeckView) bool { return deck.ID == "close_talk" && deck.Available }) {
		t.Fatalf("adult content not unlocked: %+v", adult.Home)
	}
	if adult.Balance != 200 {
		t.Fatalf("wrong balance before purchasing the bed: %d", adult.Balance)
	}
	state = readPetTestState(t, api.write(1, http.MethodPost, "/purchases", map[string]any{"item_id": "bed"}))
	assertHatchedPet(t, state, 0)
	assertPetTestItem(t, api.pet(0), "bed", 200, true, false)
	lighthouse := api.readStarted(0, api.offer(domain.PetLighthouse))
	choices := []domain.PetRoundAnswer{
		{CardID: "road", OptionID: "water"}, {CardID: "road_sign", OptionID: "flags"},
		{CardID: "helper", OptionID: "boatman"}, {CardID: "help", OptionID: "oar"},
		{CardID: "climb", OptionID: "keeper"}, {CardID: "dawn", OptionID: "shore"},
	}
	for i, answer := range choices {
		state = readPetTestState(t, api.turn(i%2, lighthouse.ID, i+1, []domain.PetRoundAnswer{answer}))
	}
	ending := state.Round.Result.Outcome
	if ending.ID != "boatman_shore" || ending.SouvenirID != "boat_coin" || api.round(0, lighthouse.ID).Result.Outcome.ID != ending.ID {
		t.Fatalf("wrong or unsaved lighthouse ending: %+v", ending)
	}
	response := api.accounts[0].call(http.MethodGet, api.path+"/album", nil)
	assertPetHTTPStatus(t, response, http.StatusOK)
	album := decodePetBody[domain.PetAlbumPage](t, response)
	for _, kind := range []string{"hatch", "growth", "story", "journey", "souvenir"} {
		if !slices.ContainsFunc(album.Entries, func(e domain.PetAlbumEntry) bool { return e.Kind == kind }) {
			t.Fatalf("missing %s in album", kind)
		}
	}
	for _, entry := range album.Entries {
		if entry.ContentID == "boat_coin" {
			readPetTestState(t, api.write(1, http.MethodPatch, fmt.Sprintf("/shelf/%d", entry.ID), map[string]any{"on_shelf": false}))
			if slices.ContainsFunc(api.pet(0).Home.Shelf, func(e domain.PetAlbumEntry) bool { return e.ID == entry.ID }) {
				t.Fatal("removed souvenir is still visible to the partner")
			}
			t.Log("growth: 5-day GET unlock, 8 new activities/5 care days, missing favorite, adult deck, purchased bed and saved lighthouse ending")
			return
		}
	}
	t.Fatal("missing lighthouse souvenir")
}

func completePetTestShort(t *testing.T, api petReleaseAPI) {
	t.Helper()
	pet := api.pet(0)
	if pet.Mission == nil {
		story := api.readStarted(0, api.offer(domain.PetStory))
		readPetTestState(t, api.turn(0, story.ID, 1, petAnswers(*story)))
		readPetTestState(t, api.turn(1, story.ID, 2, petAnswers(api.round(1, story.ID))))
		return
	}
	recipes := map[string][4]string{
		"garden_v1":     {"garden_salad", "cucumber", "tomato", "dill"},
		"breakfast_v1":  {"berry_porridge", "oats", "strawberry", "honey"},
		"warm_bowls_v1": {"rice_bowl", "rice", "peas", "sesame"},
	}
	recipe := recipes[pet.Mission.VariantID]
	for i, answer := range []domain.PetMissionAnswer{
		{RecipeID: recipe[0], BaseIngredientIDs: []string{recipe[1], recipe[2]}},
		{ToppingIngredientID: recipe[3]},
	} {
		readPetTestState(t, api.accounts[i].call(http.MethodPost, api.path+"/mission/turns", petMissionTestBody{
			Pair: api.pairs[i], Day: pet.Mission.Day, Turn: i + 1, Answer: answer,
		}))
	}
}
