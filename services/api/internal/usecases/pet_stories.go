package usecases

import (
	"context"
	"log/slog"
	"time"

	"github.com/Waycoolers/fmlbot/services/api/internal/domain"
)

func (uc *UseCase) GeneratePetStories(ctx context.Context) error {
	for range 4 {
		job, found, err := uc.pets.ClaimPetStory(ctx, time.Now())
		if err != nil || !found {
			return err
		}
		requestCtx, cancel := context.WithTimeout(ctx, domain.PetStoryTimeout)
		story, generationErr := uc.ai.GeneratePetStory(requestCtx, job.Prompt)
		cancel()
		var result *domain.PetStoryText
		if generationErr == nil && story.Valid() {
			result = &story
		} else {
			slog.Warn("Pet story generation failed", "round_id", job.RoundID)
		}
		if err := uc.pets.FinishPetStory(ctx, job, result, time.Now()); err != nil {
			return err
		}
	}
	return nil
}
