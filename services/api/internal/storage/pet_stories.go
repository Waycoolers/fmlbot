package storage

import (
	"context"
	"database/sql"
	"encoding/json"
	"errors"
	"fmt"
	"slices"
	"strconv"
	"time"

	"github.com/Waycoolers/fmlbot/pkg/errs"
	"github.com/Waycoolers/fmlbot/services/api/internal/domain"
	"github.com/jmoiron/sqlx"
)

func retryPetStory(ctx context.Context, tx *sqlx.Tx, petID, roundID int64) (*petRoundRow, error) {
	round, err := getPetRound(ctx, tx, petID, roundID)
	if err != nil {
		return nil, err
	}
	if round.Kind != domain.PetStory || round.CompletedAt == nil {
		return nil, domain.ErrPetStoryNotReady
	}
	if round.Generation == "failed" {
		if _, err := tx.ExecContext(ctx, `UPDATE couple_pet_rounds SET generation_status='pending' WHERE id=$1 AND generation_status='failed'`, round.ID); err != nil {
			return nil, err
		}
		round.Generation = "pending"
	}
	return round, nil
}

func (r *petsRepo) ClaimPetStory(ctx context.Context, now time.Time) (domain.PetStoryJob, bool, error) {
	var round petRoundRow
	err := r.db.GetContext(ctx, &round, `
		WITH candidate AS (
			SELECT r.id AS round_id FROM couple_pet_rounds r
			JOIN couple_pets p ON p.id = r.pet_id
			JOIN users a ON a.user_id=p.first_user_id AND a.partner_id=p.second_user_id AND a.pair_version=p.pair_version
			JOIN users b ON b.user_id=p.second_user_id AND b.partner_id=p.first_user_id AND b.pair_version=p.pair_version
			WHERE r.generation_status='pending' OR (r.generation_status='working' AND r.lease_until <= $1)
			ORDER BY r.id LIMIT 1 FOR UPDATE OF r SKIP LOCKED
		)
		UPDATE couple_pet_rounds SET generation_status='working', generation_attempt=generation_attempt+1, lease_until=$2
		FROM candidate WHERE id=candidate.round_id RETURNING `+petRoundColumns, now, now.Add(domain.PetStoryTimeout+time.Minute))
	if errors.Is(err, sql.ErrNoRows) {
		return domain.PetStoryJob{}, false, nil
	}
	if err != nil {
		return domain.PetStoryJob{}, false, err
	}
	if err := round.decode(); err != nil {
		return domain.PetStoryJob{}, false, err
	}
	prompt := domain.PetStoryPrompt{Pairs: make([]domain.PetStoryDetail, 0, 6)}
	for i, move := range round.Moves {
		if i >= len(round.Spec.Blocks) {
			return domain.PetStoryJob{}, false, fmt.Errorf("invalid accepted turn in pet story %d", round.ID)
		}
		cards := round.Spec.Blocks[i]
		for _, answer := range move.Answers {
			index := slices.IndexFunc(cards, func(card domain.PetCard) bool { return card.ID == answer.CardID })
			if index < 0 {
				return domain.PetStoryJob{}, false, fmt.Errorf("missing question for accepted answer in pet story %d", round.ID)
			}
			card := cards[index]
			value := answer.Text
			if answer.OptionID != "" {
				value, _ = card.Option(answer.OptionID)
			}
			if value == "" {
				return domain.PetStoryJob{}, false, fmt.Errorf("missing accepted answer in pet story %d", round.ID)
			}
			prompt.Pairs = append(prompt.Pairs, domain.PetStoryDetail{Question: card.Text, Answer: value})
		}
	}
	if len(prompt.Pairs) != 6 {
		return domain.PetStoryJob{}, false, fmt.Errorf("expected six accepted answers in pet story %d", round.ID)
	}
	return domain.PetStoryJob{RoundID: round.ID, Attempt: round.Attempt, Prompt: prompt}, true, nil
}

func (r *petsRepo) FinishPetStory(ctx context.Context, job domain.PetStoryJob, story *domain.PetStoryText, now time.Time) error {
	tx, err := r.db.BeginTxx(ctx, &sql.TxOptions{Isolation: sql.LevelReadCommitted})
	if err != nil {
		return err
	}
	defer tx.Rollback()
	var first, second, version int64
	err = tx.QueryRowContext(ctx, `SELECT p.first_user_id,p.second_user_id,p.pair_version
		FROM couple_pet_rounds r JOIN couple_pets p ON p.id=r.pet_id WHERE r.id=$1`, job.RoundID).Scan(&first, &second, &version)
	if errors.Is(err, sql.ErrNoRows) {
		return nil
	}
	if err != nil {
		return err
	}
	if err := lockMutualPair(ctx, tx, first, second, version); err != nil {
		if errors.Is(err, errs.ErrPairChanged) {
			return nil
		}
		return err
	}
	state := "failed"
	var result *string
	if story != nil && story.Valid() {
		state = "ready"
		data, err := json.Marshal(domain.PetRoundResult{Story: story})
		if err != nil {
			return err
		}
		value := string(data)
		result = &value
	}
	var petID int64
	var contentID string
	err = tx.QueryRowContext(ctx, `UPDATE couple_pet_rounds SET generation_status=$3,result=$4::jsonb,lease_until=NULL
		WHERE id=$1 AND generation_attempt=$2 AND generation_status='working' RETURNING pet_id,content_id`,
		job.RoundID, job.Attempt, state, result).Scan(&petID, &contentID)
	if errors.Is(err, sql.ErrNoRows) {
		return nil
	}
	if err != nil {
		return err
	}
	if result != nil {
		albumKey := "round:" + strconv.FormatInt(job.RoundID, 10)
		if err := addPetAlbum(ctx, tx, petID, albumKey, domain.PetAlbumEntry{
			Kind: "story", ContentID: contentID, Title: story.Title, Text: story.Text, OccurredAt: now, RoundID: &job.RoundID,
		}); err != nil {
			return err
		}
		if err := queuePetStoryPushes(ctx, tx, petID, job.RoundID, first, second, albumKey, now); err != nil {
			return err
		}
	}
	return tx.Commit()
}
