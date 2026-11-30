package storage

import (
	"context"
	"database/sql"
	"errors"

	"github.com/Waycoolers/fmlbot/services/api/internal/domain"
	"github.com/jmoiron/sqlx"
)

const petAlbumColumns = `id, kind, content_id, title, text, occurred_at, round_id, outcome_id, on_shelf`

func addPetAlbum(ctx context.Context, tx *sqlx.Tx, petID int64, key string, entry domain.PetAlbumEntry) error {
	_, err := tx.ExecContext(ctx, `
		INSERT INTO couple_pet_album (pet_id, event_key, kind, content_id, title, text, occurred_at, round_id, outcome_id, on_shelf)
		VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) ON CONFLICT (pet_id,event_key) DO NOTHING
	`, petID, key, entry.Kind, entry.ContentID, entry.Title, entry.Text, entry.OccurredAt, entry.RoundID, entry.OutcomeID, entry.OnShelf)
	return err
}

func (r *petsRepo) GetPetAlbum(ctx context.Context, userID, petID, before int64) (domain.PetAlbumPage, error) {
	tx, err := r.db.BeginTxx(ctx, &sql.TxOptions{ReadOnly: true, Isolation: sql.LevelRepeatableRead})
	if err != nil {
		return domain.PetAlbumPage{}, err
	}
	defer tx.Rollback()
	if _, err := readPairedPet(ctx, tx, userID, petID); err != nil {
		return domain.PetAlbumPage{}, err
	}
	page := domain.PetAlbumPage{Entries: make([]domain.PetAlbumEntry, 0, 31)}
	err = tx.SelectContext(ctx, &page.Entries, `SELECT `+petAlbumColumns+`
		FROM couple_pet_album WHERE pet_id = $1 AND ($2 = 0 OR id < $2)
		ORDER BY id DESC LIMIT 31
	`, petID, before)
	if len(page.Entries) > 30 {
		page.Entries = page.Entries[:30]
		page.NextBefore = page.Entries[29].ID
	}
	return page, err
}

func petShelf(ctx context.Context, tx *sqlx.Tx, petID int64) ([]domain.PetAlbumEntry, error) {
	entries := make([]domain.PetAlbumEntry, 0)
	err := tx.SelectContext(ctx, &entries, `SELECT `+petAlbumColumns+`
		FROM couple_pet_album WHERE pet_id = $1 AND on_shelf ORDER BY id
	`, petID)
	return entries, err
}

func latestPetStory(ctx context.Context, tx *sqlx.Tx, petID int64) (*domain.PetStoryLink, error) {
	var story domain.PetStoryLink
	err := tx.GetContext(ctx, &story, `SELECT round_id, title
		FROM couple_pet_album WHERE pet_id=$1 AND kind='story' AND round_id IS NOT NULL
		ORDER BY id DESC LIMIT 1`, petID)
	if errors.Is(err, sql.ErrNoRows) {
		return nil, nil
	}
	return &story, err
}

func setPetShelf(ctx context.Context, tx *sqlx.Tx, petID, entryID int64, onShelf bool) error {
	var id int64
	err := tx.GetContext(ctx, &id, `UPDATE couple_pet_album SET on_shelf=$3
		WHERE pet_id=$1 AND id=$2 AND kind='souvenir' RETURNING id`, petID, entryID, onShelf)
	if errors.Is(err, sql.ErrNoRows) {
		return domain.ErrPetAlbumEntry
	}
	return err
}
