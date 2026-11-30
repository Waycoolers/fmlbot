package storage

import (
	"context"
	"database/sql"
	"errors"

	"github.com/Waycoolers/fmlbot/pkg/errs"
	"github.com/Waycoolers/fmlbot/services/api/internal/domain"
	"github.com/jmoiron/sqlx"
)

type userProfileRow struct {
	ID          int64   `db:"user_id"`
	Username    string  `db:"username"`
	PartnerID   int64   `db:"partner_id"`
	PairVersion int64   `db:"pair_version"`
	PresetID    *string `db:"avatar_preset_id"`
	Version     *string `db:"avatar_version"`
}

const userProfileColumns = `user_id, username, partner_id, pair_version, avatar_preset_id, avatar_version`

func (r userProfileRow) response() *domain.UserResponse {
	avatar := domain.ProfileAvatar(r.ID, r.PresetID, r.Version)
	return &domain.UserResponse{ID: r.ID, Username: r.Username, PartnerID: r.PartnerID, PairVersion: r.PairVersion, Avatar: &avatar}
}

func (s *usersRepo) GetUserProfile(ctx context.Context, userID int64) (*domain.UserResponse, error) {
	var row userProfileRow
	err := s.db.GetContext(ctx, &row, `SELECT `+userProfileColumns+` FROM users WHERE user_id=$1`, userID)
	if errors.Is(err, sql.ErrNoRows) {
		return nil, errs.ErrUserNotFound
	}
	if err != nil {
		return nil, err
	}
	return row.response(), nil
}

func (s *usersRepo) GetPartnerProfile(ctx context.Context, userID int64) (*domain.UserResponse, error) {
	var row userProfileRow
	err := s.db.GetContext(ctx, &row, `SELECT partner.user_id, partner.username, partner.partner_id,
		partner.pair_version, partner.avatar_preset_id, partner.avatar_version
		FROM users viewer JOIN users partner ON partner.user_id=viewer.partner_id AND partner.partner_id=viewer.user_id
			AND partner.pair_version=viewer.pair_version
		WHERE viewer.user_id=$1 AND partner.user_id<>viewer.user_id`, userID)
	if errors.Is(err, sql.ErrNoRows) {
		return nil, errs.ErrPartnerNotFound
	}
	if err != nil {
		return nil, err
	}
	row.PairVersion = 0 // The partner profile does not advertise pair_version.
	return row.response(), nil
}

func (s *usersRepo) UpdateAvatar(ctx context.Context, userID int64, update domain.AvatarUpdate) (*domain.UserResponse, error) {
	var row userProfileRow
	var jpeg any
	if len(update.JPEG) != 0 {
		jpeg = update.JPEG
	}
	err := s.db.GetContext(ctx, &row, `
		UPDATE users SET avatar_preset_id=$2, avatar_version=$3, avatar_image=$4 WHERE user_id=$1
		RETURNING `+userProfileColumns, userID, update.PresetID, update.Version, jpeg)
	if errors.Is(err, sql.ErrNoRows) {
		return nil, errs.ErrUserNotFound
	}
	if err != nil {
		return nil, err
	}
	return row.response(), nil
}

func (s *usersRepo) GetAvatarImage(ctx context.Context, viewerID, ownerID int64, version string) ([]byte, error) {
	var data []byte
	err := s.db.GetContext(ctx, &data, `
		SELECT owner.avatar_image FROM users owner
		WHERE owner.user_id=$2 AND owner.avatar_version=$3 AND (
			owner.user_id=$1 OR EXISTS (
				SELECT 1 FROM users viewer WHERE viewer.user_id=$1 AND owner.partner_id=viewer.user_id
					AND viewer.partner_id=owner.user_id AND viewer.pair_version=owner.pair_version
			)
		)
	`, viewerID, ownerID, version)
	if errors.Is(err, sql.ErrNoRows) {
		return nil, domain.ErrAvatarNotFound
	}
	return data, err
}

func petPlayers(ctx context.Context, tx *sqlx.Tx, viewerID, partnerID int64) (*domain.PetPlayers, error) {
	var rows []userProfileRow
	err := tx.SelectContext(ctx, &rows, `SELECT `+userProfileColumns+` FROM users
		WHERE user_id IN ($1, $2) ORDER BY (user_id = $1) DESC`, viewerID, partnerID)
	if err != nil {
		return nil, err
	}
	if len(rows) != 2 {
		return nil, errs.ErrPairChanged
	}
	return &domain.PetPlayers{
		Me:      domain.PetPlayer{ID: rows[0].ID, Username: rows[0].Username, Avatar: domain.ProfileAvatar(rows[0].ID, rows[0].PresetID, rows[0].Version)},
		Partner: domain.PetPlayer{ID: rows[1].ID, Username: rows[1].Username, Avatar: domain.ProfileAvatar(rows[1].ID, rows[1].PresetID, rows[1].Version)},
	}, nil
}
