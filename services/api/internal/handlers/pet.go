package handlers

import (
	"context"
	"encoding/json"
	"errors"
	"io"
	"log/slog"
	"net/http"
	"strconv"

	"github.com/Waycoolers/fmlbot/pkg/errs"
	"github.com/Waycoolers/fmlbot/pkg/middlewares"
	"github.com/Waycoolers/fmlbot/services/api/internal/domain"
)

func (h *Handler) RegisterPetRoutes(mux *http.ServeMux) {
	mux.HandleFunc("GET /pet", h.getPet)
	mux.HandleFunc("POST /pet", h.updatePet(domain.PetCreate))
	mux.HandleFunc("POST /pet/{id}/warm", h.updatePet(domain.PetWarm))
	mux.HandleFunc("POST /pet/{id}/hatch-seen", h.updatePet(domain.PetSeeHatch))
	mux.HandleFunc("POST /pet/{id}/care", h.updatePet(domain.PetRecordCare))
	mux.HandleFunc("POST /pet/{id}/mission/turns", h.updatePet(domain.PetPlayMission))
	mux.HandleFunc("POST /pet/{id}/purchases", h.updatePet(domain.PetPurchase))
	mux.HandleFunc("PATCH /pet/{id}/name", h.updatePet(domain.PetRename))
	mux.HandleFunc("POST /pet/{id}/stroke", h.updatePet(domain.PetStrokeToday))
	mux.HandleFunc("POST /pet/{id}/rest", h.updatePet(domain.PetRest))
	mux.HandleFunc("PATCH /pet/{id}/favorite", h.updatePet(domain.PetFavorite))
	mux.HandleFunc("POST /pet/{id}/rounds", h.updatePet(domain.PetStartRound))
	mux.HandleFunc("GET /pet/{id}/rounds/{round_id}", h.getPetRound)
	mux.HandleFunc("POST /pet/{id}/rounds/{round_id}/turns", h.updatePet(domain.PetPlayRound))
	mux.HandleFunc("POST /pet/{id}/rounds/{round_id}/generation/retry", h.updatePet(domain.PetRetryStory))
	mux.HandleFunc("GET /pet/{id}/album", h.getPetAlbum)
	mux.HandleFunc("PATCH /pet/{id}/shelf/{entry_id}", h.updatePet(domain.PetSetShelf))
}

func authenticatedViewer(w http.ResponseWriter, r *http.Request) (int64, bool) {
	w.Header().Set("Cache-Control", "no-store")
	userID, ok := r.Context().Value(middlewares.UserIDKey).(int64)
	if !ok || userID <= 0 {
		http.Error(w, "unauthorized", http.StatusUnauthorized)
		return 0, false
	}
	return userID, true
}

func (h *Handler) getPet(w http.ResponseWriter, r *http.Request) {
	userID, ok := authenticatedViewer(w, r)
	if !ok {
		return
	}
	state, err := h.uc.GetPet(r.Context(), userID, r.URL.Query().Get("contract") == "3")
	if err != nil {
		writePetError(w, err)
		return
	}
	sendJson(w, http.StatusOK, state)
}

func (h *Handler) getPetRound(w http.ResponseWriter, r *http.Request) {
	userID, ok := authenticatedViewer(w, r)
	if !ok {
		return
	}
	id, roundID := petPathID(r, "id"), petPathID(r, "round_id")
	if id <= 0 || roundID <= 0 {
		writePetError(w, errs.ErrBadRequest)
		return
	}
	state, err := h.uc.GetPetRound(r.Context(), userID, id, roundID)
	if err != nil {
		writePetError(w, err)
		return
	}
	sendJson(w, http.StatusOK, state)
}

func (h *Handler) getPetAlbum(w http.ResponseWriter, r *http.Request) {
	userID, ok := authenticatedViewer(w, r)
	if !ok {
		return
	}
	id := petPathID(r, "id")
	var before int64
	var err error
	if raw := r.URL.Query().Get("before"); raw != "" {
		before, err = strconv.ParseInt(raw, 10, 64)
	}
	if err != nil || id <= 0 || before < 0 {
		writePetError(w, errs.ErrBadRequest)
		return
	}
	page, err := h.uc.GetPetAlbum(r.Context(), userID, id, before)
	if err != nil {
		writePetError(w, err)
		return
	}
	sendJson(w, http.StatusOK, page)
}

func petPathID(r *http.Request, key string) int64 {
	id, err := strconv.ParseInt(r.PathValue(key), 10, 64)
	if err != nil {
		return 0
	}
	return id
}

type petUpdateRequest struct {
	Pair struct {
		PartnerID int64  `json:"partner_id"`
		Version   *int64 `json:"version"`
	} `json:"pair"`
	Action         domain.PetCareAction     `json:"action"`
	Day            string                   `json:"day"`
	Turn           int                      `json:"turn"`
	Answer         *domain.PetMissionAnswer `json:"answer"`
	VariantID      string                   `json:"variant_id"`
	ItemID         string                   `json:"item_id"`
	Name           string                   `json:"name"`
	ActivityID     string                   `json:"activity_id"`
	Kind           string                   `json:"kind"`
	ContentID      string                   `json:"content_id"`
	ContentVersion int                      `json:"content_version"`
	Answers        []domain.PetRoundAnswer  `json:"answers"`
	OnShelf        *bool                    `json:"on_shelf"`
}

func (h *Handler) updatePet(operation domain.PetOperation) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		userID, ok := authenticatedViewer(w, r)
		if !ok {
			return
		}

		var request petUpdateRequest
		decoder := json.NewDecoder(r.Body)
		decoder.DisallowUnknownFields()
		if err := decoder.Decode(&request); err != nil || request.Pair.Version == nil || decoder.Decode(new(any)) != io.EOF {
			writePetError(w, errs.ErrBadRequest)
			return
		}
		state, err := h.uc.UpdatePet(r.Context(), userID, domain.PetUpdate{
			Operation:      operation,
			Modern:         r.URL.Query().Get("contract") == "3",
			Pair:           domain.PetPair{PartnerID: request.Pair.PartnerID, Version: *request.Pair.Version},
			PetID:          petPathID(r, "id"),
			Action:         request.Action,
			Day:            request.Day,
			Turn:           request.Turn,
			Answer:         request.Answer,
			VariantID:      request.VariantID,
			ItemID:         request.ItemID,
			Name:           request.Name,
			ActivityID:     request.ActivityID,
			Kind:           request.Kind,
			ContentID:      request.ContentID,
			ContentVersion: request.ContentVersion,
			RoundID:        petPathID(r, "round_id"),
			Answers:        request.Answers,
			EntryID:        petPathID(r, "entry_id"),
			OnShelf:        request.OnShelf,
		})
		if err != nil {
			writePetError(w, err)
			return
		}
		sendJson(w, http.StatusOK, state)
	}
}

func writePetError(w http.ResponseWriter, err error) {
	var status int
	var code string
	switch {
	case errors.Is(err, errs.ErrBadRequest):
		status, code = http.StatusBadRequest, "bad_request"
	case errors.Is(err, domain.ErrPetInvalidName):
		status, code = http.StatusBadRequest, "invalid_name"
	case errors.Is(err, errs.ErrUserNotFound):
		status, code = http.StatusNotFound, "user_not_found"
	case errors.Is(err, errs.ErrPairChanged):
		status, code = http.StatusConflict, "pair_changed"
	case errors.Is(err, domain.ErrPetChanged):
		status, code = http.StatusConflict, "pet_changed"
	case errors.Is(err, domain.ErrPetNotHatched):
		status, code = http.StatusConflict, "pet_not_hatched"
	case errors.Is(err, domain.ErrPetCareDayChanged):
		status, code = http.StatusConflict, "care_day_changed"
	case errors.Is(err, domain.ErrPetMissionRequired):
		status, code = http.StatusConflict, "mission_required"
	case errors.Is(err, domain.ErrPetLegacyCareActive):
		status, code = http.StatusConflict, "legacy_care_active"
	case errors.Is(err, domain.ErrPetMissionDayChanged):
		status, code = http.StatusConflict, "mission_day_changed"
	case errors.Is(err, domain.ErrPetMissionVariantChanged):
		status, code = http.StatusConflict, "mission_variant_changed"
	case errors.Is(err, domain.ErrPetMissionTurnTaken):
		status, code = http.StatusConflict, "mission_turn_taken"
	case errors.Is(err, domain.ErrPetMissionTurnUnavailable):
		status, code = http.StatusConflict, "mission_turn_unavailable"
	case errors.Is(err, domain.ErrPetMissionWrongAnswer):
		status, code = http.StatusUnprocessableEntity, "mission_wrong_answer"
	case errors.Is(err, domain.ErrPetInsufficientStars):
		status, code = http.StatusConflict, "insufficient_stars"
	case errors.Is(err, domain.ErrPetBedRequired):
		status, code = http.StatusConflict, "pet_bed_required"
	case errors.Is(err, domain.ErrPetOfferChanged):
		status, code = http.StatusConflict, "pet_offer_changed"
	case errors.Is(err, domain.ErrPetRoundChanged):
		status, code = http.StatusConflict, "pet_round_changed"
	case errors.Is(err, domain.ErrPetDeckLocked):
		status, code = http.StatusConflict, "pet_deck_locked"
	case errors.Is(err, domain.ErrPetAgeLocked):
		status, code = http.StatusConflict, "pet_age_locked"
	case errors.Is(err, domain.ErrPetQuizOpen):
		status, code = http.StatusConflict, "pet_quiz_open"
	case errors.Is(err, domain.ErrPetStoryNotReady):
		status, code = http.StatusConflict, "pet_story_not_ready"
	case errors.Is(err, domain.ErrPetAlbumEntry):
		status, code = http.StatusNotFound, "pet_album_entry_not_found"
	default:
		slog.Error("Pet request failed", "error", err)
		status, code = http.StatusInternalServerError, "internal_error"
		err = errors.New("internal error")
	}
	sendJson(w, status, map[string]string{"code": code, "error": err.Error()})
}

func (h *Handler) GeneratePetStories(ctx context.Context) {
	if err := h.uc.GeneratePetStories(ctx); err != nil {
		slog.Warn("Pet story worker failed", "error", err)
	}
}
