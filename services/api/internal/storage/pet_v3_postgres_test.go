package storage

import (
	"bytes"
	"image"
	"image/color"
	"image/jpeg"
	"image/png"
	"net/http"
	"net/http/httptest"
	"reflect"
	"slices"
	"testing"
	"time"

	"github.com/Waycoolers/fmlbot/services/api/internal/domain"
	"github.com/jmoiron/sqlx"
)

func testPetV3(t *testing.T, db *sqlx.DB, accounts [2]petTestClient, pairs [2]domain.PetPair, path string, petID int64, now *time.Time) string {
	t.Helper()
	api := petReleaseAPI{t: t, accounts: accounts, pairs: pairs, path: path}
	read := func(i int) domain.PetState {
		t.Helper()
		return readPetTestState(t, accounts[i].call(http.MethodGet, "/pet?contract=3", nil))
	}
	adult := read(0).Pet
	if home := adult.Home; home.Growth != nil || home.Age != domain.PetAdult || home.GrowthEvent == nil ||
		home.GrowthEvent.Age != domain.PetAdult || !home.GrowthEvent.OccurredAt.Equal(*api.pet(0).Home.Growth.AdultAt) {
		t.Fatalf("v3 exposed legacy growth or lost the adult milestone: %+v", home)
	}
	day := adult.Home.Day
	stroke := func(i int) domain.PetState {
		return readPetTestState(t, api.write(i, http.MethodPost, "/stroke?contract=3", map[string]any{"day": day}))
	}
	stroke(0)
	stroke(1)
	for range 2 {
		state := readPetTestState(t, api.write(0, http.MethodPost, "/rest?contract=3", nil))
		if !state.Pet.Home.Resting || state.Pet.Balance != adult.Balance || !read(1).Pet.Home.Resting {
			t.Fatalf("rest was not shared, or changed the balance: %+v", state.Pet)
		}
	}
	assertPetTestError(t, api.write(1, http.MethodPost, "/stroke?contract=3", map[string]any{"day": "2000-01-01"}), http.StatusConflict, "care_day_changed")
	if !read(0).Pet.Home.Resting {
		t.Fatal("stale stroke woke the pet")
	}
	if state := stroke(1); state.Pet.Home.Resting || !state.Pet.Home.Care.StrokedByMe ||
		state.Pet.Balance != adult.Balance || read(0).Pet.Home.Resting {
		t.Fatalf("an already marked stroke did not wake the pet for both players: %+v", state.Pet)
	}
	var strokeCount int
	err := db.Get(&strokeCount, `SELECT count(*) FROM couple_pet_strokes WHERE pet_id=$1 AND care_day=$2`, petID, day)
	if err != nil || strokeCount != 2 {
		t.Fatalf("rest or wake changed the count of strokes: %d (%v)", strokeCount, err)
	}
	t.Log("rest: shared purchase, guarded action, repeated rest and repeated stroke, unchanged stars and care count")

	const variant = "orchard_toast_v3"
	balance := adult.Balance
	var dishes []domain.PetDinnerDish
	for index, ending := range []struct {
		answer  domain.PetMissionAnswer
		id      string
		wishMet bool
	}{
		{domain.PetMissionAnswer{MethodID: "skillet", AdditionID: "walnut"}, "skillet_walnut", true},
		{domain.PetMissionAnswer{MethodID: "oven", AdditionID: "oat_crumbs"}, "oven_crumbs", true},
		{domain.PetMissionAnswer{MethodID: "warm", AdditionID: "honey"}, "warm_honey", false},
	} {
		i, finish := index%len(accounts), ending.answer
		for range 6 {
			*now = now.AddDate(0, 0, 1)
			if domain.ScheduledPetMission(now.In(petTimeZone), true).VariantID == variant {
				break
			}
		}
		start := read(i).Pet.Mission
		if start == nil || start.VariantID != variant || start.Dinner.Compose == nil || len(start.Dinner.Compose.PlateOptions) != 2 || start.Dinner.Compose.Plate != nil {
			t.Fatalf("missing test dinner: %+v", start)
		}
		day := start.Day
		play := func(who, turn int, variantID string, answer domain.PetMissionAnswer) *httptest.ResponseRecorder {
			return api.write(who, http.MethodPost, "/mission/turns?contract=3",
				map[string]any{"variant_id": variantID, "day": day, "turn": turn, "answer": answer})
		}
		assertPetTestError(t, play(i, 1, "garden_v1", domain.PetMissionAnswer{}), http.StatusConflict, "mission_variant_changed")
		assertPetTestError(t, play(1-i, 2, variant, finish), http.StatusConflict, "mission_turn_unavailable")
		assertPetTestError(t, play(i, 1, variant, domain.PetMissionAnswer{BaseID: "rye_toast", BaseIngredientIDs: []string{"pear", "pear"}}),
			http.StatusUnprocessableEntity, "mission_wrong_answer")
		opening := domain.PetMissionAnswer{BaseID: "rye_toast", BaseIngredientIDs: []string{"apple", "pear"}}
		assertMissionAward(t, play(i, 1, variant, opening), balance+10, 1, 10, 0)
		slices.Reverse(opening.BaseIngredientIDs)
		assertMissionAward(t, play(i, 1, variant, opening), balance+10, 1, 0, 0)
		waiting, partner := read(i).Pet.Mission, read(1-i).Pet.Mission
		plate := partner.Dinner.Compose.Plate
		if !partner.CanPlay || waiting.CanPlay || partner.Turns[0].ByMe || !waiting.Turns[0].ByMe ||
			plate == nil || plate.Base.ID != "rye_toast" || len(plate.Ingredients) != 2 || len(partner.Dinner.Compose.FinishOptions) != 3 ||
			!reflect.DeepEqual(plate, waiting.Dinner.Compose.Plate) {
			t.Fatalf("wrong shared plate or turn: %+v", partner)
		}
		legacy := api.pet(1 - i)
		if legacy.Mission != nil || !slices.ContainsFunc(legacy.Home.Offers, func(o domain.PetOffer) bool {
			return o.Kind == "dinner" && !o.Available && o.Reason == "client_update_required"
		}) {
			t.Fatal("the old client was offered an unsupported turn")
		}
		assertPetTestError(t, play(i, 2, variant, finish), http.StatusConflict, "mission_turn_unavailable")
		assertPetTestError(t, play(1-i, 2, variant, domain.PetMissionAnswer{MethodID: "skillet", AdditionID: "oat_crumbs"}),
			http.StatusUnprocessableEntity, "mission_wrong_answer")
		var earned int
		for _, response := range parallelPetRequests(8, func(_ int) *httptest.ResponseRecorder { return play(1-i, 2, variant, finish) }) {
			state := readPetTestState(t, response)
			earned += state.MissionResult.StarsAwarded
			if state.Pet.Balance != balance+40 || state.Pet.Mission.StarsEarned != 40 {
				t.Fatalf("wrong dinner balance: %+v", state)
			}
		}
		if earned != 30 {
			t.Fatalf("duplicate endings awarded %d stars", earned)
		}
		balance += 40
		dish := read(i).Pet.Mission.Dinner.Compose.Result
		if dish == nil || dish.ID != ending.id || dish.WishMet == nil || *dish.WishMet != ending.wishMet || dish.Reaction == "" ||
			!reflect.DeepEqual(dish, read(1-i).Pet.Mission.Dinner.Compose.Result) {
			t.Fatalf("missing or unequal saved shared dish: %+v", dish)
		}
		for _, previous := range dishes {
			if dish.ID == previous.ID || dish.Title == previous.Title || dish.Presentation == previous.Presentation || dish.Reaction == previous.Reaction {
				t.Fatalf("two endings yielded the same dish or reaction: %+v / %+v", previous, dish)
			}
		}
		dishes = append(dishes, *dish)
		var completed int
		err := db.Get(&completed, `SELECT count(*) FROM couple_pet_activities WHERE pet_id=$1 AND source=$2`, petID, "mission:"+day)
		if err != nil || completed != 1 {
			t.Fatalf("wrong count of completed dinners: %d (%v)", completed, err)
		}
	}
	t.Log("dinner: three finishes for the same plate, two fulfill the wish, private variant rollout and idempotent rewards")
	return testProfileAvatars(t, db, accounts)
}

func testProfileAvatars(t *testing.T, db *sqlx.DB, accounts [2]petTestClient) string {
	t.Helper()
	alfa, beta := accounts[0], accounts[1]
	profile := func(response *httptest.ResponseRecorder) domain.UserResponse {
		t.Helper()
		assertPetHTTPStatus(t, response, http.StatusOK)
		result := decodePetBody[domain.UserResponse](t, response)
		if result.Avatar == nil {
			t.Fatal("profile missing avatar")
		}
		return result
	}
	removeAvatar := func(i int) {
		t.Helper()
		owner, partner := accounts[i], accounts[1-i]
		initials := domain.Avatar{Kind: "initials"}
		for range 2 {
			if got := profile(owner.call(http.MethodPatch, "/users/me/avatar", map[string]string{"kind": "initials"})); *got.Avatar != initials {
				t.Fatalf("avatar deletion gave %+v", got.Avatar)
			}
		}
		for _, got := range []domain.UserResponse{
			profile(owner.call(http.MethodGet, "/users/me", nil)),
			profile(partner.call(http.MethodGet, "/users/partner", nil)),
		} {
			if got.ID != owner.id || *got.Avatar != initials {
				t.Fatalf("refresh after avatar deletion returned %+v", got)
			}
		}
		var cleared bool
		err := db.Get(&cleared, `SELECT avatar_preset_id IS NULL AND avatar_version IS NULL AND avatar_image IS NULL FROM users WHERE user_id=$1`, owner.id)
		if err != nil || !cleared {
			t.Fatalf("avatar fields were not cleared: %v, %v", cleared, err)
		}
	}
	if got := profile(alfa.call(http.MethodGet, "/users/me", nil)); got.Avatar.Kind != "initials" {
		t.Fatalf("existing account did not default to initials: %+v", got)
	}
	preset := profile(alfa.call(http.MethodPatch, "/users/me/avatar", map[string]string{"kind": "preset", "preset_id": "fox"}))
	if got := profile(beta.call(http.MethodGet, "/users/partner", nil)); got.ID != alfa.id || *got.Avatar != *preset.Avatar || got.Avatar.PresetID != "fox" {
		t.Fatalf("partner did not get the new preset: %+v", got)
	}
	assertPetTestError(t, alfa.call(http.MethodPatch, "/users/me/avatar", map[string]string{"kind": "preset", "preset_id": "unknown"}),
		http.StatusBadRequest, "avatar_invalid_preset")
	removeAvatar(0)
	profile(alfa.call(http.MethodPatch, "/users/me/avatar", map[string]string{"kind": "preset", "preset_id": "fox"}))

	upload := func(mediaType string, data []byte) *httptest.ResponseRecorder {
		request := httptest.NewRequest(http.MethodPut, "/users/me/avatar", bytes.NewReader(data))
		request.Header.Set("Authorization", "Bearer "+beta.token)
		request.Header.Set("Content-Type", mediaType)
		response := httptest.NewRecorder()
		beta.api.ServeHTTP(response, request)
		return response
	}
	source := image.NewRGBA(image.Rect(0, 0, 600, 400))
	source.SetRGBA(300, 200, color.RGBA{R: 130, A: 255})
	var encoded bytes.Buffer
	if err := png.Encode(&encoded, source); err != nil {
		t.Fatal(err)
	}
	encoded.WriteString("private embedded metadata")
	custom := profile(upload("image/png", encoded.Bytes()))
	if custom.Avatar.Kind != "upload" || custom.Avatar.URL == "" || len(custom.Avatar.URL) > 100 {
		t.Fatalf("wrong custom avatar: %+v", custom)
	}
	for _, viewer := range accounts {
		data := viewer.call(http.MethodGet, custom.Avatar.URL, nil)
		assertPetHTTPStatus(t, data, http.StatusOK)
		config, err := jpeg.DecodeConfig(bytes.NewReader(data.Body.Bytes()))
		if err != nil || config.Width != 256 || config.Height != 256 || bytes.Contains(data.Body.Bytes(), []byte("private embedded metadata")) ||
			data.Header().Get("Content-Type") != "image/jpeg" || data.Header().Get("Cache-Control") != "no-store" {
			t.Fatalf("invalid normalized avatar response (%+v, %v)", config, err)
		}
	}
	assertPetHTTPStatus(t, (petTestClient{api: alfa.api}).call(http.MethodGet, custom.Avatar.URL, nil), http.StatusUnauthorized)
	assertPetTestError(t, upload("image/jpeg", encoded.Bytes()), http.StatusBadRequest, "avatar_invalid_image")
	assertPetTestError(t, upload("image/png", []byte("broken file")), http.StatusBadRequest, "avatar_invalid_image")
	assertPetTestError(t, upload("image/gif", []byte("GIF89a")), http.StatusUnsupportedMediaType, "avatar_unsupported_format")
	assertPetTestError(t, upload("image/png", make([]byte, domain.AvatarUploadMaxBytes+1)), http.StatusRequestEntityTooLarge, "avatar_too_large")
	encoded.Reset()
	if err := png.Encode(&encoded, image.NewGray(image.Rect(0, 0, 4097, 1))); err != nil {
		t.Fatal(err)
	}
	assertPetTestError(t, upload("image/png", encoded.Bytes()), http.StatusUnprocessableEntity, "avatar_invalid_dimensions")
	if got := profile(alfa.call(http.MethodGet, "/users/partner", nil)); *got.Avatar != *custom.Avatar {
		t.Fatalf("failed upload changed the partner's avatar: %+v", got)
	}
	removeAvatar(1)
	for _, viewer := range accounts {
		assertPetTestError(t, viewer.call(http.MethodGet, custom.Avatar.URL, nil), http.StatusNotFound, "avatar_not_found")
	}
	encoded.Reset()
	if err := png.Encode(&encoded, image.NewGray(image.Rect(0, 0, 25, 25))); err != nil {
		t.Fatal(err)
	}
	updated := profile(upload("image/png", encoded.Bytes()))
	if updated.Avatar.URL == custom.Avatar.URL {
		t.Fatal("new image kept old URL")
	}
	if got := profile(upload("image/png", encoded.Bytes())); got.Avatar.URL != updated.Avatar.URL {
		t.Fatal("retry of the same image changed its URL")
	}
	for i, viewer := range accounts {
		players := readPetTestState(t, viewer.call(http.MethodGet, "/pet?contract=3", nil)).Players
		if players == nil || players.Me.ID != viewer.id || players.Partner.ID != accounts[1-i].id ||
			[]domain.Avatar{players.Me.Avatar, players.Partner.Avatar}[i] != *preset.Avatar ||
			[]domain.Avatar{players.Me.Avatar, players.Partner.Avatar}[1-i] != *updated.Avatar {
			t.Fatalf("wrong viewer-relative players: %+v", players)
		}
	}
	t.Log("avatars: preset/photo deletion clears storage and shows initials to both accounts, old JPEG returns 404 for owner and partner")
	return updated.Avatar.URL
}
