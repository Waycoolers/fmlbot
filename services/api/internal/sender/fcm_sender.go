package sender

import (
	"context"
	"database/sql"
	"errors"
	"strconv"
	"time"

	"firebase.google.com/go/v4"
	"firebase.google.com/go/v4/messaging"
	"github.com/Waycoolers/fmlbot/pkg/errs"
	"github.com/Waycoolers/fmlbot/services/api/internal/domain"
	"google.golang.org/api/option"
)

type FCMSender struct {
	client *messaging.Client
	repo   domain.FCMRepo
}

func NewFCMSender(ctx context.Context, repo domain.FCMRepo, credentialsFile string) (domain.Sender, error) {
	opt := option.WithAuthCredentialsFile(
		option.ServiceAccount,
		credentialsFile,
	)

	app, err := firebase.NewApp(ctx, nil, opt)
	if err != nil {
		return nil, err
	}

	client, err := app.Messaging(ctx)
	if err != nil {
		return nil, err
	}

	return &FCMSender{
		client: client,
		repo:   repo,
	}, nil
}

func (s *FCMSender) SendMessage(ctx context.Context, update domain.MessageRequest) error {
	token, err := s.repo.GetFCMToken(ctx, update.UserID)
	if err != nil {
		return err
	}

	msg := &messaging.Message{
		Token: token,
		Notification: &messaging.Notification{
			Title: "Новое сообщение",
			Body:  update.Text,
		},
	}

	_, err = s.client.Send(ctx, msg)
	return err
}

func (s *FCMSender) SendImportantDatesNotification(ctx context.Context, update domain.ImportantDateMessage) error {
	for _, userID := range update.UserIDs {
		token, err := s.repo.GetFCMToken(ctx, userID)
		if errors.Is(err, sql.ErrNoRows) {
			return errs.ErrRecipientUnavailable
		}
		if err != nil {
			return err
		}

		msg := &messaging.Message{
			Token: token,
			Notification: &messaging.Notification{
				Title: "Важная дата",
				Body:  update.PlainMessage,
			},
		}

		_, err = s.client.Send(ctx, msg)
		if messaging.IsUnregistered(err) {
			return errs.ErrRecipientUnavailable
		}
		if err != nil {
			return err
		}
	}

	return nil
}

func (s *FCMSender) SendPetStoryReady(ctx context.Context, token string, push domain.PetStoryPush) error {
	ttl := 24 * time.Hour
	// The client verifies the active account before showing a local notification.
	msg := &messaging.Message{
		Token: token,
		Data: map[string]string{
			"type":           domain.PetStoryReadyPushType,
			"event_id":       push.EventID(),
			"recipient_id":   strconv.FormatInt(push.RecipientID, 10),
			"pet_id":         strconv.FormatInt(push.PetID, 10),
			"round_id":       strconv.FormatInt(push.RoundID, 10),
			"album_entry_id": strconv.FormatInt(push.AlbumEntryID, 10),
		},
		Android: &messaging.AndroidConfig{TTL: &ttl},
		APNS: &messaging.APNSConfig{
			Headers: map[string]string{
				"apns-push-type":  "background",
				"apns-priority":   "5",
				"apns-expiration": strconv.FormatInt(time.Now().Add(ttl).Unix(), 10),
			},
			Payload: &messaging.APNSPayload{Aps: &messaging.Aps{ContentAvailable: true}},
		},
		Webpush: &messaging.WebpushConfig{Headers: map[string]string{"TTL": "86400"}},
	}
	_, err := s.client.Send(ctx, msg)
	if messaging.IsUnregistered(err) {
		return errs.ErrRecipientUnavailable
	}
	return err
}
