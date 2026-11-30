package storage

import (
	"context"
	"database/sql"
	"encoding/json"
	"errors"
	"fmt"
	"time"

	"github.com/Waycoolers/fmlbot/services/api/internal/domain"
	"github.com/jmoiron/sqlx"
)

type petMission struct {
	definition       domain.PetMissionDefinition
	firstByFirstUser bool
	firstAnswer      *domain.PetMissionAnswer
	secondAnswer     *domain.PetMissionAnswer
	dinnerResult     *domain.PetDinnerDish
}

func loadPetMission(ctx context.Context, tx *sqlx.Tx, petID int64, day string, resetsAt time.Time, modern bool) (petMission, error) {
	var mission petMission
	var kind domain.PetMissionType
	var variantID string
	var first, second, result []byte
	err := tx.QueryRowContext(ctx, `
		SELECT mission_type, variant_id, first_by_first_user, first_answer, second_answer, dinner_result
		FROM couple_pet_missions WHERE pet_id = $1 AND mission_day = $2
	`, petID, day).Scan(&kind, &variantID, &mission.firstByFirstUser, &first, &second, &result)
	if errors.Is(err, sql.ErrNoRows) {
		return petMission{definition: domain.ScheduledPetMission(resetsAt.AddDate(0, 0, -1), modern)}, nil
	}
	if err != nil {
		return petMission{}, err
	}
	definition, ok := domain.FindPetMissionDefinition(kind, variantID)
	if !ok {
		return petMission{}, fmt.Errorf("unknown pet mission variant %q of type %q", variantID, kind)
	}
	mission.definition = definition
	if err := json.Unmarshal(first, &mission.firstAnswer); err != nil {
		return petMission{}, err
	}
	if second != nil {
		if err := json.Unmarshal(second, &mission.secondAnswer); err != nil {
			return petMission{}, err
		}
	}
	if result != nil {
		if err := json.Unmarshal(result, &mission.dinnerResult); err != nil {
			return petMission{}, err
		}
	}
	return mission, nil
}

func (m petMission) currentTurn() int {
	switch {
	case m.firstAnswer == nil:
		return 1
	case m.secondAnswer == nil:
		return 2
	default:
		return 0
	}
}

func (m petMission) canPlay(byFirstUser bool) bool {
	return m.firstAnswer == nil || (m.secondAnswer == nil && m.firstByFirstUser != byFirstUser)
}

func (m petMission) view(byFirstUser bool, day string, resetsAt time.Time) *domain.PetMission {
	turn := m.currentTurn()
	state := &domain.PetMission{
		Type:             m.definition.Type,
		VariantID:        m.definition.VariantID,
		Day:              day,
		ResetsAt:         resetsAt,
		CanPlay:          m.canPlay(byFirstUser),
		Turns:            make([]domain.PetMissionTurn, 0, 2),
		Completed:        turn == 0,
		TurnReward:       domain.PetMissionTurnReward,
		CompletionReward: domain.PetMissionCompletionReward,
		DailyMax:         domain.PetMissionDailyMax,
		ContentVersion:   m.definition.ContentVersion,
	}
	if turn != 0 {
		state.CurrentTurn = &turn
	}
	firstByMe := m.firstByFirstUser == byFirstUser
	if m.firstAnswer != nil {
		state.Turns = append(state.Turns, domain.PetMissionTurn{Turn: 1, ByMe: firstByMe, Answer: *m.firstAnswer})
		state.StarsEarned = state.TurnReward
	}
	if m.secondAnswer != nil {
		state.Turns = append(state.Turns, domain.PetMissionTurn{Turn: 2, ByMe: !firstByMe, Answer: *m.secondAnswer})
		state.StarsEarned = state.DailyMax
	}
	if m.definition.IsCompose() {
		state.Dinner = m.definition.ComposeDinnerDisplay(m.firstAnswer, m.dinnerResult)
	} else if state.Type == domain.PetMissionDinner {
		var toppingRecipeID string
		if m.firstAnswer != nil && !firstByMe {
			toppingRecipeID = m.firstAnswer.RecipeID
		}
		state.Dinner = m.definition.DinnerDisplay(toppingRecipeID)
	} else {
		state.Lullaby = domain.PetLullabyDisplay()
	}
	return state
}

func playPetMission(ctx context.Context, tx *sqlx.Tx, pet *petRow, byFirstUser bool, day string, resetsAt, now time.Time, update domain.PetUpdate) (*domain.PetMissionResult, error) {
	if update.Day != day {
		return nil, domain.ErrPetMissionDayChanged
	}
	legacy, err := legacyPetCareStarted(ctx, tx, pet.ID, day)
	if err != nil {
		return nil, err
	}
	if legacy {
		return nil, domain.ErrPetLegacyCareActive
	}
	mission, err := loadPetMission(ctx, tx, pet.ID, day, resetsAt, update.Modern)
	if err != nil {
		return nil, err
	}
	if mission.definition.Type == domain.PetMissionLullaby && mission.firstAnswer == nil {
		return nil, domain.ErrPetOfferChanged
	}
	if (!update.Modern && mission.definition.IsCompose()) ||
		((update.Modern || update.VariantID != "") && update.VariantID != mission.definition.VariantID) {
		return nil, domain.ErrPetMissionVariantChanged
	}
	result := &domain.PetMissionResult{Turn: update.Turn}
	accepted, acceptedByFirstUser := mission.firstAnswer, mission.firstByFirstUser
	if update.Turn == 2 {
		accepted, acceptedByFirstUser = mission.secondAnswer, !mission.firstByFirstUser
	}
	if accepted != nil {
		if acceptedByFirstUser == byFirstUser && accepted.Matches(*update.Answer) {
			return result, nil
		}
		return nil, domain.ErrPetMissionTurnTaken
	}
	if mission.currentTurn() != update.Turn || !mission.canPlay(byFirstUser) {
		return nil, domain.ErrPetMissionTurnUnavailable
	}
	if !mission.definition.Accepts(update.Turn, *update.Answer, mission.firstAnswer) {
		return nil, domain.ErrPetMissionWrongAnswer
	}
	var dish *domain.PetDinnerDish
	if update.Turn == 2 && mission.definition.IsCompose() {
		dish = mission.definition.ResolveDinner(*mission.firstAnswer, *update.Answer)
	}
	if err := savePetMissionTurn(ctx, tx, pet.ID, day, byFirstUser, mission.definition, update.Turn, *update.Answer, dish); err != nil {
		return nil, err
	}
	result.StarsAwarded = domain.PetMissionTurnReward
	if update.Turn == 2 {
		result.CompletionStarsAwarded = domain.PetMissionCompletionReward
		result.StarsAwarded += result.CompletionStarsAwarded
		if err := recordPetActivity(ctx, tx, pet.ID, "mission:"+day, string(mission.definition.Type), now); err != nil {
			return nil, err
		}
	}
	return result, creditPetStars(ctx, tx, pet, result.StarsAwarded)
}

func savePetMissionTurn(ctx context.Context, tx *sqlx.Tx, petID int64, day string, byFirstUser bool, definition domain.PetMissionDefinition, turn int, answer domain.PetMissionAnswer, dish *domain.PetDinnerDish) error {
	encoded, err := json.Marshal(answer)
	if err != nil {
		return err
	}
	var result sql.Result
	if turn == 1 {
		result, err = tx.ExecContext(ctx, `
			INSERT INTO couple_pet_missions (pet_id, mission_day, mission_type, variant_id, first_by_first_user, first_answer)
			VALUES ($1, $2, $3, $4, $5, $6::jsonb) ON CONFLICT (pet_id, mission_day) DO NOTHING
		`, petID, day, definition.Type, definition.VariantID, byFirstUser, string(encoded))
	} else {
		var dinnerResult *string
		if dish != nil {
			data, err := json.Marshal(dish)
			if err != nil {
				return err
			}
			value := string(data)
			dinnerResult = &value
		}
		result, err = tx.ExecContext(ctx, `
			UPDATE couple_pet_missions SET second_answer = $3::jsonb, dinner_result = $4::jsonb
			WHERE pet_id = $1 AND mission_day = $2 AND second_answer IS NULL
		`, petID, day, string(encoded), dinnerResult)
	}
	if err != nil {
		return err
	}
	rows, err := result.RowsAffected()
	if err != nil {
		return err
	}
	if rows != 1 {
		return domain.ErrPetMissionTurnTaken
	}
	return nil
}
