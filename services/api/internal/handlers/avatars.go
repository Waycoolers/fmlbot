package handlers

import (
	"encoding/json"
	"errors"
	"io"
	"log/slog"
	"mime"
	"net/http"
	"strconv"

	"github.com/Waycoolers/fmlbot/pkg/errs"
	"github.com/Waycoolers/fmlbot/services/api/internal/domain"
)

func (h *Handler) RegisterAvatarRoutes(mux *http.ServeMux) {
	mux.HandleFunc("PATCH /users/me/avatar", h.chooseAvatar)
	mux.HandleFunc("PUT /users/me/avatar", h.uploadAvatar)
	mux.HandleFunc("GET /users/{id}/avatar/{version}", h.getAvatarImage)
}

func (h *Handler) chooseAvatar(w http.ResponseWriter, r *http.Request) {
	userID, ok := authenticatedViewer(w, r)
	if !ok {
		return
	}
	var request struct {
		Kind     string `json:"kind"`
		PresetID string `json:"preset_id"`
	}
	decoder := json.NewDecoder(r.Body)
	decoder.DisallowUnknownFields()
	if err := decoder.Decode(&request); err != nil || decoder.Decode(new(any)) != io.EOF {
		writeAvatarError(w, errs.ErrBadRequest)
		return
	}
	profile, err := h.uc.ChooseAvatar(r.Context(), userID, request.Kind, request.PresetID)
	if err != nil {
		writeAvatarError(w, err)
		return
	}
	sendJson(w, http.StatusOK, profile)
}

func (h *Handler) uploadAvatar(w http.ResponseWriter, r *http.Request) {
	userID, ok := authenticatedViewer(w, r)
	if !ok {
		return
	}
	mediaType, _, _ := mime.ParseMediaType(r.Header.Get("Content-Type"))
	data, err := io.ReadAll(http.MaxBytesReader(w, r.Body, domain.AvatarUploadMaxBytes))
	if err != nil {
		var limit *http.MaxBytesError
		if errors.As(err, &limit) {
			writeAvatarError(w, domain.ErrAvatarTooLarge)
		} else {
			writeAvatarError(w, domain.ErrAvatarInvalidImage)
		}
		return
	}
	profile, err := h.uc.UploadAvatar(r.Context(), userID, mediaType, data)
	if err != nil {
		writeAvatarError(w, err)
		return
	}
	sendJson(w, http.StatusOK, profile)
}

func (h *Handler) getAvatarImage(w http.ResponseWriter, r *http.Request) {
	viewerID, ok := authenticatedViewer(w, r)
	if !ok {
		return
	}
	ownerID, err := strconv.ParseInt(r.PathValue("id"), 10, 64)
	if err != nil {
		writeAvatarError(w, domain.ErrAvatarNotFound)
		return
	}
	data, err := h.uc.GetAvatarImage(r.Context(), viewerID, ownerID, r.PathValue("version"))
	if err != nil {
		writeAvatarError(w, err)
		return
	}
	w.Header().Set("Content-Type", "image/jpeg")
	w.Header().Set("Content-Length", strconv.Itoa(len(data)))
	w.Header().Set("X-Content-Type-Options", "nosniff")
	_, _ = w.Write(data)
}

func writeAvatarError(w http.ResponseWriter, err error) {
	var status int
	var code string
	switch {
	case errors.Is(err, errs.ErrBadRequest):
		status, code = http.StatusBadRequest, "bad_request"
	case errors.Is(err, domain.ErrAvatarInvalidPreset):
		status, code = http.StatusBadRequest, "avatar_invalid_preset"
	case errors.Is(err, domain.ErrAvatarInvalidImage):
		status, code = http.StatusBadRequest, "avatar_invalid_image"
	case errors.Is(err, domain.ErrAvatarTooLarge):
		status, code = http.StatusRequestEntityTooLarge, "avatar_too_large"
	case errors.Is(err, domain.ErrAvatarUnsupportedFormat):
		status, code = http.StatusUnsupportedMediaType, "avatar_unsupported_format"
	case errors.Is(err, domain.ErrAvatarInvalidDimensions):
		status, code = http.StatusUnprocessableEntity, "avatar_invalid_dimensions"
	case errors.Is(err, domain.ErrAvatarNotFound):
		status, code = http.StatusNotFound, "avatar_not_found"
	case errors.Is(err, errs.ErrUserNotFound):
		status, code = http.StatusNotFound, "user_not_found"
	default:
		slog.Error("Avatar request failed", "error", err)
		status, code = http.StatusInternalServerError, "internal_error"
		err = errors.New("internal error")
	}
	sendJson(w, status, map[string]string{"code": code, "error": err.Error()})
}
