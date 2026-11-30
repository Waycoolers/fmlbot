package storage

import (
	"context"
	"database/sql"
	"errors"
	"time"

	"github.com/Waycoolers/fmlbot/pkg/errs"
	"github.com/Waycoolers/fmlbot/services/api/internal/domain"
	"github.com/jmoiron/sqlx"
)

func queuePetStoryPushes(ctx context.Context, tx *sqlx.Tx, petID, roundID, first, second int64, albumKey string, now time.Time) error {
	_, err := tx.ExecContext(ctx, `
		INSERT INTO pet_story_push_deliveries (round_id, recipient_id, album_entry_id, next_attempt_at)
		SELECT $2, member.user_id, album.id, $6
		FROM couple_pet_album album
		CROSS JOIN (VALUES ($3::bigint), ($4::bigint)) AS member(user_id)
		WHERE album.pet_id=$1 AND album.event_key=$5 AND album.kind='story' AND album.round_id=$2
		ON CONFLICT (round_id, recipient_id) DO NOTHING
	`, petID, roundID, first, second, albumKey, now)
	return err
}

func (r *petsRepo) DuePetStoryPushes(ctx context.Context, now time.Time) ([]domain.PetStoryPushKey, error) {
	var pending []domain.PetStoryPushKey
	err := r.db.SelectContext(ctx, &pending, `
		SELECT round_id, recipient_id FROM pet_story_push_deliveries
		WHERE processed_at IS NULL AND next_attempt_at <= $1
		ORDER BY next_attempt_at, round_id, recipient_id LIMIT 16
	`, now)
	return pending, err
}

func (r *petsRepo) DeliverPetStoryPush(ctx context.Context, key domain.PetStoryPushKey, now time.Time, send func(context.Context, string, domain.PetStoryPush) error) error {
	tx, err := r.db.BeginTxx(ctx, nil)
	if err != nil {
		return err
	}
	defer tx.Rollback()

	// Unlinking deletes the pet before changing membership. A key-share lock
	// serializes delivery with that deletion while allowing ordinary pet updates.
	push := domain.PetStoryPush{PetStoryPushKey: key}
	err = tx.GetContext(ctx, &push.PetID, `
		SELECT p.id FROM couple_pet_rounds r
		JOIN couple_pets p ON p.id=r.pet_id
		JOIN users a ON a.user_id=p.first_user_id AND a.partner_id=p.second_user_id AND a.pair_version=p.pair_version
		JOIN users b ON b.user_id=p.second_user_id AND b.partner_id=p.first_user_id AND b.pair_version=p.pair_version
		WHERE r.id=$1 AND r.kind='story' AND r.generation_status='ready'
			AND $2 IN (p.first_user_id, p.second_user_id)
		FOR KEY SHARE OF p
	`, key.RoundID, key.RecipientID)
	if err != nil && !errors.Is(err, sql.ErrNoRows) {
		return err
	}
	member := err == nil
	err = tx.GetContext(ctx, &push.AlbumEntryID, `
		SELECT album_entry_id FROM pet_story_push_deliveries
		WHERE round_id=$1 AND recipient_id=$2 AND processed_at IS NULL AND next_attempt_at <= $3
		FOR UPDATE SKIP LOCKED
	`, key.RoundID, key.RecipientID, now)
	if errors.Is(err, sql.ErrNoRows) {
		return nil
	}
	if err != nil {
		return err
	}

	var delivered bool
	var retryErr error
	if member {
		var token string
		// A token may be revoked or transferred to another account. Use the
		// current binding and keep it stable until the publish attempt ends.
		err := tx.GetContext(ctx, &token, `SELECT fcm_token FROM user_devices WHERE user_id=$1 FOR SHARE`, key.RecipientID)
		if err != nil && !errors.Is(err, sql.ErrNoRows) {
			return err
		}
		if token != "" {
			err = send(ctx, token, push)
			delivered = err == nil
			if err != nil && !errors.Is(err, errs.ErrRecipientUnavailable) {
				retryErr = err
			}
		}
	}
	if retryErr != nil {
		_, err = tx.ExecContext(ctx, `
			UPDATE pet_story_push_deliveries SET next_attempt_at=$3 WHERE round_id=$1 AND recipient_id=$2
		`, key.RoundID, key.RecipientID, now.Add(time.Minute))
	} else {
		_, err = tx.ExecContext(ctx, `
			UPDATE pet_story_push_deliveries
			SET processed_at=$3, delivered_at=CASE WHEN $4 THEN $3::timestamptz END
			WHERE round_id=$1 AND recipient_id=$2
		`, key.RoundID, key.RecipientID, now, delivered)
	}
	if err != nil {
		return err
	}
	if err := tx.Commit(); err != nil {
		return err
	}
	return retryErr
}
