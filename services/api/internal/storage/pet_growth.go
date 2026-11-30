package storage

import (
	"context"
	"time"

	"github.com/Waycoolers/fmlbot/services/api/internal/domain"
	"github.com/jmoiron/sqlx"
)

func recordPetStroke(ctx context.Context, tx *sqlx.Tx, petID int64, day string, byFirstUser bool, now time.Time) error {
	_, err := tx.ExecContext(ctx, `
		INSERT INTO couple_pet_strokes (pet_id, care_day, by_first_user, stroked_at)
		VALUES ($1, $2, $3, $4) ON CONFLICT DO NOTHING
	`, petID, day, byFirstUser, now)
	return err
}

func petStrokeStatus(ctx context.Context, tx *sqlx.Tx, petID int64, day string, byFirstUser bool) (domain.PetStrokeStatus, error) {
	var state domain.PetStrokeStatus
	err := tx.QueryRowContext(ctx, `
		SELECT count(*) FILTER (WHERE by_first_user = $3) > 0,
		       count(*) FILTER (WHERE by_first_user <> $3) > 0
		FROM couple_pet_strokes WHERE pet_id = $1 AND care_day = $2
	`, petID, day, byFirstUser).Scan(&state.StrokedByMe, &state.StrokedByPartner)
	state.Completed = state.StrokedByMe && state.StrokedByPartner
	return state, err
}

func recordPetActivity(ctx context.Context, tx *sqlx.Tx, petID int64, source, activityID string, now time.Time) error {
	_, err := tx.ExecContext(ctx, `
		INSERT INTO couple_pet_activities (pet_id, source, activity_id, completed_at)
		VALUES ($1, $2, $3, $4) ON CONFLICT DO NOTHING
	`, petID, source, activityID, now)
	return err
}

type petGrowthStats struct {
	activities int
	careDays   int
	fourth     *time.Time
	third      *time.Time
	walk       bool
	mine       bool
	partner    bool
}

func measurePetGrowth(ctx context.Context, tx *sqlx.Tx, petID int64, after *time.Time, now time.Time, mine, partner string) (petGrowthStats, error) {
	var stats petGrowthStats
	err := tx.QueryRowContext(ctx, `
		WITH activities AS (
			SELECT completed_at, activity_id FROM couple_pet_activities
			WHERE pet_id = $1 AND ($2::timestamptz IS NULL OR completed_at > $2) AND completed_at <= $3
		), joint_days AS (
			SELECT max(stroked_at) AS completed_at FROM couple_pet_strokes
			WHERE pet_id = $1 AND stroked_at <= $3
			GROUP BY care_day HAVING count(*) = 2 AND ($2::timestamptz IS NULL OR max(stroked_at) > $2)
		)
		SELECT count(*), (SELECT count(*) FROM joint_days),
			(SELECT completed_at FROM activities ORDER BY completed_at OFFSET 3 LIMIT 1),
			(SELECT completed_at FROM joint_days ORDER BY completed_at OFFSET 2 LIMIT 1),
			count(*) FILTER (WHERE activity_id = 'walk') > 0,
			count(*) FILTER (WHERE activity_id = $4) > 0,
			count(*) FILTER (WHERE activity_id = $5) > 0
		FROM activities
	`, petID, after, now, mine, partner).Scan(&stats.activities, &stats.careDays, &stats.fourth, &stats.third, &stats.walk, &stats.mine, &stats.partner)
	return stats, err
}

func petAge(row petRow) domain.PetAge {
	if row.AdultAt != nil {
		return domain.PetAdult
	}
	if row.GrownAt != nil {
		return domain.PetGrown
	}
	return domain.PetBaby
}

// Both accounts' row locks are held by the caller, including when GET records a time-only milestone.
func refreshPetGrowth(ctx context.Context, tx *sqlx.Tx, row *petRow, byFirstUser bool, now time.Time) (domain.PetGrowth, error) {
	mine, partner := row.FirstFavorite, row.SecondFavorite
	if !byFirstUser {
		mine, partner = partner, mine
	}
	growth := domain.PetGrowth{
		HatchedAt: row.HatchedAt.In(petTimeZone), GrowNotBefore: row.HatchedAt.Add(5 * 24 * time.Hour).In(petTimeZone),
		Favorites: domain.PetFavorites{Mine: mine, Partner: partner, Options: domain.PetFavoriteOptions()},
	}
	end := now
	if row.AdultAt != nil {
		end = *row.AdultAt
	}
	stats, err := measurePetGrowth(ctx, tx, row.ID, row.GrownAt, end, mine, partner)
	if err != nil {
		return domain.PetGrowth{}, err
	}
	if row.GrownAt == nil && stats.fourth != nil && stats.third != nil {
		at := growth.GrowNotBefore
		for _, event := range []time.Time{*stats.fourth, *stats.third} {
			if event.After(at) {
				at = event
			}
		}
		if !at.After(now) {
			if err := savePetGrowth(ctx, tx, row.ID, domain.PetGrown, at); err != nil {
				return domain.PetGrowth{}, err
			}
			row.GrownAt = &at
			stats, err = measurePetGrowth(ctx, tx, row.ID, row.GrownAt, now, mine, partner)
			if err != nil {
				return domain.PetGrowth{}, err
			}
		}
	}
	growth.Activities = domain.PetProgress{Done: stats.activities, Required: 4}
	growth.CareDays = domain.PetProgress{Done: stats.careDays, Required: 3}
	if row.GrownAt != nil {
		growth.Activities.Required, growth.CareDays.Required = 8, 5
		growth.WalkDone = stats.walk
		growth.Favorites.MineDone, growth.Favorites.PartnerDone = stats.mine, stats.partner
		if row.AdultAt == nil && stats.activities >= 8 && stats.careDays >= 5 && stats.walk {
			if err := savePetGrowth(ctx, tx, row.ID, domain.PetAdult, now); err != nil {
				return domain.PetGrowth{}, err
			}
			row.AdultAt = &now
		}
	}
	growth.Age = petAge(*row)
	growth.GrownAt, growth.AdultAt = localPetTime(row.GrownAt), localPetTime(row.AdultAt)
	return growth, nil
}

func localPetTime(at *time.Time) *time.Time {
	if at == nil {
		return nil
	}
	local := at.In(petTimeZone)
	return &local
}

func savePetGrowth(ctx context.Context, tx *sqlx.Tx, petID int64, age domain.PetAge, at time.Time) error {
	_, err := tx.ExecContext(ctx, `
		UPDATE couple_pets SET grown_at = CASE WHEN $2 = 'grown' THEN $3 ELSE grown_at END,
			adult_at = CASE WHEN $2 = 'adult' THEN $3 ELSE adult_at END WHERE id = $1
	`, petID, age, at)
	if err != nil {
		return err
	}
	title := "Питомец подрос"
	if age == domain.PetAdult {
		title = "Питомец стал взрослым"
	}
	return addPetAlbum(ctx, tx, petID, "growth:"+string(age), domain.PetAlbumEntry{
		Kind: "growth", ContentID: string(age), Title: title, OccurredAt: at,
	})
}
