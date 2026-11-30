package sender

import (
	"context"
	"database/sql"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"reflect"
	"testing"

	"firebase.google.com/go/v4"
	"github.com/Waycoolers/fmlbot/pkg/errs"
	"github.com/Waycoolers/fmlbot/services/api/internal/domain"
	"google.golang.org/api/option"
)

type testDateFCMTokens struct{ domain.FCMRepo }

func (testDateFCMTokens) GetFCMToken(_ context.Context, userID int64) (string, error) {
	if userID == 101 {
		return "fixture-date-device", nil
	}
	return "", sql.ErrNoRows
}

func TestFCMStoryAndExistingNotifications(t *testing.T) {
	type message struct {
		Token        string            `json:"token"`
		Data         map[string]string `json:"data"`
		Notification *struct {
			Title string `json:"title"`
			Body  string `json:"body"`
		} `json:"notification"`
	}
	sent := make(chan message, 8)
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodPost || r.URL.Path != "/v1/projects/local-push-test/messages:send" {
			t.Errorf("unexpected FCM request: %s %s", r.Method, r.URL.Path)
			w.WriteHeader(http.StatusBadRequest)
			return
		}
		var body struct{ Message message }
		if err := json.NewDecoder(r.Body).Decode(&body); err != nil {
			t.Errorf("cannot decode FCM request: %v", err)
			w.WriteHeader(http.StatusBadRequest)
			return
		}
		sent <- body.Message
		w.Header().Set("Content-Type", "application/json")
		if body.Message.Token == "fixture-removed-device" {
			w.WriteHeader(http.StatusNotFound)
			_, _ = w.Write([]byte(`{"error":{"code":404,"status":"NOT_FOUND","message":"fixture unregistered","details":[{"@type":"type.googleapis.com/google.firebase.fcm.v1.FcmError","errorCode":"UNREGISTERED"}]}}`))
			return
		}
		_, _ = w.Write([]byte(`{"name":"projects/local-push-test/messages/123"}`))
	}))
	defer server.Close()

	ctx := context.Background()
	app, err := firebase.NewApp(ctx, &firebase.Config{ProjectID: "local-push-test"},
		option.WithEndpoint(server.URL+"/v1"), option.WithHTTPClient(server.Client()))
	if err != nil {
		t.Fatal(err)
	}
	client, err := app.Messaging(ctx)
	if err != nil {
		t.Fatal(err)
	}
	sender := &FCMSender{client: client, repo: testDateFCMTokens{}}
	story := domain.PetStoryPush{
		PetStoryPushKey: domain.PetStoryPushKey{RoundID: 41, RecipientID: 101},
		PetID:           7,
		AlbumEntryID:    88,
	}
	if err := sender.SendPetStoryReady(ctx, "fixture-story-device", story); err != nil {
		t.Fatal(err)
	}
	want := map[string]string{
		"type": "pet_story_ready", "event_id": "pet_story_ready:41:101", "recipient_id": "101",
		"pet_id": "7", "round_id": "41", "album_entry_id": "88",
	}
	if msg := <-sent; msg.Token != "fixture-story-device" || msg.Notification != nil || !reflect.DeepEqual(msg.Data, want) {
		t.Fatalf("unexpected story push: %+v", msg)
	}
	if err := sender.SendPetStoryReady(ctx, "fixture-removed-device", story); !errors.Is(err, errs.ErrRecipientUnavailable) {
		t.Fatalf("unregistered device was not terminal: %v", err)
	}
	<-sent

	if err := sender.SendImportantDatesNotification(ctx, domain.ImportantDateMessage{UserIDs: []int64{101}, PlainMessage: "Тестовая дата"}); err != nil {
		t.Fatal(err)
	}
	if msg := <-sent; msg.Token != "fixture-date-device" || msg.Notification == nil ||
		msg.Notification.Title != "Важная дата" || msg.Notification.Body != "Тестовая дата" {
		t.Fatalf("existing date notification was changed: %+v", msg)
	}
	if err := sender.SendMessage(ctx, domain.MessageRequest{UserID: 101, Text: "Тестовое сообщение"}); err != nil {
		t.Fatal(err)
	}
	if msg := <-sent; msg.Token != "fixture-date-device" || msg.Notification == nil ||
		msg.Notification.Title != "Новое сообщение" || msg.Notification.Body != "Тестовое сообщение" {
		t.Fatalf("existing generic notification was changed: %+v", msg)
	}
}
