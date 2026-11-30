package handlers

import (
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"net/http"
	"strings"

	"github.com/Waycoolers/fmlbot/pkg/errs"
)

func (h *Handler) RegisterFCMRoutes(mux *http.ServeMux) {
	mux.HandleFunc("POST /users/fcm-token", h.updateFCMToken)
	mux.HandleFunc("DELETE /users/fcm-token", h.updateFCMToken)
}

func (h *Handler) updateFCMToken(w http.ResponseWriter, r *http.Request) {
	userID, ok := authenticatedViewer(w, r)
	if !ok {
		return
	}
	var req struct {
		Token string `json:"fcm_token"`
	}
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil || strings.TrimSpace(req.Token) == "" || len(req.Token) > 255 {
		http.Error(w, "valid fcm_token is required", http.StatusBadRequest)
		return
	}

	var err error
	status := http.StatusOK
	if r.Method == http.MethodDelete {
		err = h.uc.RevokeFCMToken(r.Context(), userID, req.Token)
		status = http.StatusNoContent
	} else {
		err = h.uc.ProcessFCMToken(r.Context(), userID, req.Token)
	}
	if errors.Is(err, errs.ErrUserNotFound) {
		http.Error(w, err.Error(), http.StatusNotFound)
		return
	}
	if err != nil {
		slog.Error("FCM token update failed", "user_id", userID, "error_type", fmt.Sprintf("%T", err))
		http.Error(w, "internal error", http.StatusInternalServerError)
		return
	}
	w.WriteHeader(status)
}
