package usecases

import (
	"context"
	"fmt"
	"log/slog"
	"time"

	"github.com/Waycoolers/fmlbot/services/api/internal/domain"
)

func (uc *UseCase) DeliverPetStoryPushes(ctx context.Context, now time.Time, sender domain.PetStoryPushSender) error {
	jobs, err := uc.pets.DuePetStoryPushes(ctx, now)
	if err != nil {
		return err
	}
	send := func(ctx context.Context, token string, event domain.PetStoryPush) error {
		sendCtx, cancel := context.WithTimeout(ctx, 5*time.Second)
		defer cancel()
		return sender.SendPetStoryReady(sendCtx, token, event)
	}
	for _, key := range jobs {
		if err := uc.pets.DeliverPetStoryPush(ctx, key, now, send); err != nil {
			if ctx.Err() != nil {
				return ctx.Err()
			}
			// Provider error strings may contain information about a device.
			slog.Warn("Pet story push attempt failed", "event_id", key.EventID(), "error_type", fmt.Sprintf("%T", err))
		}
	}
	return nil
}
