package usecases

import (
	"context"
	"strings"
	"time"
	"unicode"
	"unicode/utf8"

	"github.com/Waycoolers/fmlbot/pkg/errs"
	"github.com/Waycoolers/fmlbot/services/api/internal/domain"
)

func (uc *UseCase) GetPet(ctx context.Context, userID int64, modern bool) (domain.PetState, error) {
	return uc.pets.GetPet(ctx, userID, modern)
}

func (uc *UseCase) GetPetRound(ctx context.Context, userID, petID, roundID int64) (domain.PetRoundView, error) {
	return uc.pets.GetPetRound(ctx, userID, petID, roundID)
}

func (uc *UseCase) GetPetAlbum(ctx context.Context, userID, petID, before int64) (domain.PetAlbumPage, error) {
	return uc.pets.GetPetAlbum(ctx, userID, petID, before)
}

func (uc *UseCase) UpdatePet(ctx context.Context, userID int64, update domain.PetUpdate) (domain.PetState, error) {
	if update.Pair.PartnerID <= 0 || update.Pair.PartnerID == userID || update.Pair.Version < 0 ||
		(update.Operation != domain.PetCreate && update.PetID <= 0) {
		return domain.PetState{}, errs.ErrBadRequest
	}
	if update.Operation == domain.PetRecordCare || update.Operation == domain.PetPlayMission || update.Operation == domain.PetStrokeToday {
		if _, err := time.Parse(time.DateOnly, update.Day); err != nil {
			return domain.PetState{}, errs.ErrBadRequest
		}
	}

	switch update.Operation {
	case domain.PetCreate, domain.PetWarm, domain.PetSeeHatch, domain.PetStrokeToday, domain.PetRest:
	case domain.PetRecordCare:
		switch update.Action {
		case domain.PetFeed, domain.PetPlay, domain.PetStroke:
		default:
			return domain.PetState{}, errs.ErrBadRequest
		}
	case domain.PetPlayMission:
		if update.Turn < 1 || update.Turn > 2 || update.Answer == nil {
			return domain.PetState{}, errs.ErrBadRequest
		}
	case domain.PetPurchase:
		if domain.PetItemPrice(update.ItemID) == 0 {
			return domain.PetState{}, errs.ErrBadRequest
		}
	case domain.PetRename:
		update.Name = strings.TrimSpace(update.Name)
		if update.Name == "" || utf8.RuneCountInString(update.Name) > domain.PetNameMaxLength ||
			strings.ContainsFunc(update.Name, unicode.IsControl) {
			return domain.PetState{}, domain.ErrPetInvalidName
		}
	case domain.PetFavorite:
		if !domain.IsPetFavorite(update.ActivityID) {
			return domain.PetState{}, errs.ErrBadRequest
		}
	case domain.PetStartRound:
		if update.ContentID == "" || len(update.ContentID) > 64 || update.ContentVersion <= 0 {
			return domain.PetState{}, errs.ErrBadRequest
		}
		switch update.Kind {
		case domain.PetStory, domain.PetQuiz:
			if _, err := time.Parse(time.DateOnly, update.Day); err != nil {
				return domain.PetState{}, errs.ErrBadRequest
			}
		case domain.PetWalk, domain.PetLighthouse:
			if update.Day != "" {
				return domain.PetState{}, errs.ErrBadRequest
			}
		default:
			return domain.PetState{}, errs.ErrBadRequest
		}
	case domain.PetPlayRound:
		if update.RoundID <= 0 || update.Turn < 1 || update.Turn > 6 || len(update.Answers) == 0 || len(update.Answers) > 5 {
			return domain.PetState{}, errs.ErrBadRequest
		}
	case domain.PetRetryStory:
		if update.RoundID <= 0 {
			return domain.PetState{}, errs.ErrBadRequest
		}
	case domain.PetSetShelf:
		if update.EntryID <= 0 || update.OnShelf == nil {
			return domain.PetState{}, errs.ErrBadRequest
		}
	default:
		return domain.PetState{}, errs.ErrBadRequest
	}
	return uc.pets.UpdatePet(ctx, userID, update)
}
