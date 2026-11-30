package storage

import (
	"context"
	"database/sql"
	"errors"
	"time"
	_ "time/tzdata"

	"github.com/Waycoolers/fmlbot/pkg/errs"
	"github.com/Waycoolers/fmlbot/services/api/internal/domain"
	"github.com/jmoiron/sqlx"
)

type petsRepo struct {
	db  *sqlx.DB
	now func() time.Time
}

type petRow struct {
	ID              int64      `db:"id"`
	FirstWarmed     bool       `db:"first_warmed"`
	SecondWarmed    bool       `db:"second_warmed"`
	FirstHatchSeen  bool       `db:"first_hatch_seen"`
	SecondHatchSeen bool       `db:"second_hatch_seen"`
	Species         *string    `db:"species"`
	Name            *string    `db:"name"`
	Balance         int64      `db:"balance"`
	Appearance      *string    `db:"appearance"`
	HatchedAt       *time.Time `db:"hatched_at"`
	GrownAt         *time.Time `db:"grown_at"`
	AdultAt         *time.Time `db:"adult_at"`
	FirstFavorite   string     `db:"first_favorite"`
	SecondFavorite  string     `db:"second_favorite"`
	Resting         bool       `db:"resting"`
}

var petTimeZone = func() *time.Location {
	loc, err := time.LoadLocation("Europe/Moscow")
	if err != nil {
		panic(err)
	}
	return loc
}()

func currentPetDay(now time.Time) (day string, resetsAt time.Time) {
	local := now.In(petTimeZone)
	year, month, date := local.Date()
	return local.Format(time.DateOnly), time.Date(year, month, date+1, 0, 0, 0, 0, petTimeZone)
}

func (r *petsRepo) GetPet(ctx context.Context, userID int64, modern bool) (domain.PetState, error) {
	tx, err := r.db.BeginTxx(ctx, &sql.TxOptions{Isolation: sql.LevelReadCommitted})
	if err != nil {
		return domain.PetState{}, err
	}
	defer tx.Rollback()

	pair, err := currentPetPair(ctx, tx, userID)
	if err != nil {
		return domain.PetState{}, err
	}
	if pair.PartnerID == 0 {
		return domain.PetState{Status: domain.PetUnpaired}, nil
	}
	if err := lockMutualPair(ctx, tx, userID, pair.PartnerID, pair.Version); err != nil {
		return domain.PetState{}, err
	}

	firstID, secondID := min(userID, pair.PartnerID), max(userID, pair.PartnerID)
	row, err := getPetRow(ctx, tx, firstID, secondID, pair.Version)
	var state domain.PetState
	if errors.Is(err, sql.ErrNoRows) {
		state = domain.PetState{Status: domain.PetEmpty, Pair: &pair}
		err = nil
	} else if err == nil {
		state, err = petState(ctx, tx, pair, userID == firstID, &row, r.now(), modern)
	}
	if err != nil {
		return domain.PetState{}, err
	}
	if modern {
		state.Players, err = petPlayers(ctx, tx, userID, pair.PartnerID)
		if err != nil {
			return domain.PetState{}, err
		}
	}
	return state, tx.Commit()
}

func currentPetPair(ctx context.Context, tx *sqlx.Tx, userID int64) (domain.PetPair, error) {
	var pair domain.PetPair
	err := tx.QueryRowContext(ctx, `
		SELECT COALESCE(partner.user_id, 0), viewer.pair_version
		FROM users viewer
		LEFT JOIN users partner ON partner.user_id = viewer.partner_id
			AND partner.partner_id = viewer.user_id AND partner.pair_version = viewer.pair_version
			AND partner.user_id > 0 AND partner.user_id <> viewer.user_id
		WHERE viewer.user_id = $1
	`, userID).Scan(&pair.PartnerID, &pair.Version)
	if errors.Is(err, sql.ErrNoRows) {
		return pair, errs.ErrUserNotFound
	}
	return pair, err
}

func readPairedPet(ctx context.Context, tx *sqlx.Tx, userID, petID int64) (bool, error) {
	pair, err := currentPetPair(ctx, tx, userID)
	if err != nil {
		return false, err
	}
	if pair.PartnerID == 0 {
		return false, errs.ErrPairChanged
	}
	first, second := min(userID, pair.PartnerID), max(userID, pair.PartnerID)
	var id int64
	err = tx.GetContext(ctx, &id, `SELECT id FROM couple_pets WHERE first_user_id=$1 AND second_user_id=$2 AND pair_version=$3`, first, second, pair.Version)
	if errors.Is(err, sql.ErrNoRows) || (err == nil && id != petID) {
		return false, domain.ErrPetChanged
	}
	return userID == first, err
}

func (r *petsRepo) UpdatePet(ctx context.Context, userID int64, update domain.PetUpdate) (domain.PetState, error) {
	tx, err := r.db.BeginTxx(ctx, &sql.TxOptions{Isolation: sql.LevelReadCommitted})
	if err != nil {
		return domain.PetState{}, err
	}
	defer tx.Rollback()

	// The same locks serialize both participants' requests and changes to their pair.
	pair := update.Pair
	if err := lockMutualPair(ctx, tx, userID, pair.PartnerID, pair.Version); err != nil {
		return domain.PetState{}, err
	}
	firstID, secondID := min(userID, pair.PartnerID), max(userID, pair.PartnerID)
	if update.Operation == domain.PetCreate {
		_, err := tx.ExecContext(ctx, `
			INSERT INTO couple_pets (first_user_id, second_user_id, pair_version) VALUES ($1, $2, $3)
			ON CONFLICT (first_user_id, second_user_id, pair_version) DO NOTHING
		`, firstID, secondID, pair.Version)
		if err != nil {
			return domain.PetState{}, err
		}
	}

	row, err := getPetRow(ctx, tx, firstID, secondID, pair.Version)
	if errors.Is(err, sql.ErrNoRows) {
		return domain.PetState{}, domain.ErrPetChanged
	}
	if err != nil {
		return domain.PetState{}, err
	}
	now := r.now()
	byFirstUser := userID == firstID
	var result petUpdateResult
	if update.Operation != domain.PetCreate {
		if row.ID != update.PetID {
			return domain.PetState{}, domain.ErrPetChanged
		}
		result, err = applyPetUpdate(ctx, tx, &row, byFirstUser, now, update)
		if err != nil {
			return domain.PetState{}, err
		}
	}

	state, err := petState(ctx, tx, pair, byFirstUser, &row, now, update.Modern)
	if err != nil {
		return domain.PetState{}, err
	}
	if update.Modern {
		state.Players, err = petPlayers(ctx, tx, userID, pair.PartnerID)
		if err != nil {
			return domain.PetState{}, err
		}
	}
	state.CareResult = result.care
	state.MissionResult = result.mission
	state.RoundResult = result.receipt
	if result.round != nil {
		state.Round = result.round.view(byFirstUser)
	}
	return state, tx.Commit()
}

func getPetRow(ctx context.Context, tx *sqlx.Tx, firstID, secondID, version int64) (petRow, error) {
	var row petRow
	err := tx.GetContext(ctx, &row, `
		SELECT id, first_warmed, second_warmed, first_hatch_seen, second_hatch_seen, species, name, balance,
			appearance, hatched_at, grown_at, adult_at, first_favorite, second_favorite, resting
		FROM couple_pets WHERE first_user_id = $1 AND second_user_id = $2 AND pair_version = $3
	`, firstID, secondID, version)
	return row, err
}

type petUpdateResult struct {
	care    *domain.PetCareResult
	mission *domain.PetMissionResult
	round   *petRoundRow
	receipt *domain.PetRoundReceipt
}

func applyPetUpdate(ctx context.Context, tx *sqlx.Tx, row *petRow, byFirstUser bool, now time.Time, update domain.PetUpdate) (petUpdateResult, error) {
	if update.Operation == domain.PetWarm {
		return petUpdateResult{}, warmPet(ctx, tx, row, byFirstUser, now)
	}
	if row.Species == nil {
		return petUpdateResult{}, domain.ErrPetNotHatched
	}

	day, resetsAt := currentPetDay(now)
	switch update.Operation {
	case domain.PetSeeHatch:
		if byFirstUser {
			row.FirstHatchSeen = true
		} else {
			row.SecondHatchSeen = true
		}
		_, err := tx.ExecContext(ctx, `
			UPDATE couple_pets SET first_hatch_seen = $2, second_hatch_seen = $3 WHERE id = $1
		`, row.ID, row.FirstHatchSeen, row.SecondHatchSeen)
		return petUpdateResult{}, err
	case domain.PetRecordCare:
		legacy, err := legacyPetCareStarted(ctx, tx, row.ID, day)
		if err != nil {
			return petUpdateResult{}, err
		}
		if !legacy {
			return petUpdateResult{}, domain.ErrPetMissionRequired
		}
		if update.Day != day {
			return petUpdateResult{}, domain.ErrPetCareDayChanged
		}
		result, err := recordPetCare(ctx, tx, row, byFirstUser, day, update.Action)
		if err == nil && update.Action == domain.PetStroke {
			err = recordPetStroke(ctx, tx, row.ID, day, byFirstUser, now)
		}
		return petUpdateResult{care: result}, err
	case domain.PetPlayMission:
		result, err := playPetMission(ctx, tx, row, byFirstUser, day, resetsAt, now, update)
		return petUpdateResult{mission: result}, err
	case domain.PetStrokeToday:
		if update.Day != day {
			return petUpdateResult{}, domain.ErrPetCareDayChanged
		}
		if err := recordPetStroke(ctx, tx, row.ID, day, byFirstUser, now); err != nil {
			return petUpdateResult{}, err
		}
		return petUpdateResult{}, setPetResting(ctx, tx, row, false)
	case domain.PetRest:
		return petUpdateResult{}, setPetResting(ctx, tx, row, true)
	case domain.PetFavorite:
		if byFirstUser {
			row.FirstFavorite = update.ActivityID
		} else {
			row.SecondFavorite = update.ActivityID
		}
		_, err := tx.ExecContext(ctx, `UPDATE couple_pets SET first_favorite=$2, second_favorite=$3 WHERE id=$1`,
			row.ID, row.FirstFavorite, row.SecondFavorite)
		return petUpdateResult{}, err
	case domain.PetStartRound:
		if _, err := refreshPetGrowth(ctx, tx, row, byFirstUser, now); err != nil {
			return petUpdateResult{}, err
		}
		round, err := startPetRound(ctx, tx, row, day, resetsAt, now, update)
		return petUpdateResult{round: round}, err
	case domain.PetPlayRound:
		round, receipt, err := playPetRound(ctx, tx, row, byFirstUser, now, update)
		return petUpdateResult{round: round, receipt: receipt}, err
	case domain.PetRetryStory:
		round, err := retryPetStory(ctx, tx, row.ID, update.RoundID)
		return petUpdateResult{round: round}, err
	case domain.PetSetShelf:
		return petUpdateResult{}, setPetShelf(ctx, tx, row.ID, update.EntryID, *update.OnShelf)
	case domain.PetPurchase:
		return petUpdateResult{}, purchasePetItem(ctx, tx, row, update.ItemID)
	case domain.PetRename:
		_, err := tx.ExecContext(ctx, `UPDATE couple_pets SET name = $2 WHERE id = $1`, row.ID, update.Name)
		row.Name = &update.Name
		return petUpdateResult{}, err
	default:
		return petUpdateResult{}, errs.ErrBadRequest
	}
}

func warmPet(ctx context.Context, tx *sqlx.Tx, row *petRow, byFirstUser bool, now time.Time) error {
	if row.Species != nil || (byFirstUser && row.FirstWarmed) || (!byFirstUser && row.SecondWarmed) {
		return nil
	}
	if byFirstUser {
		row.FirstWarmed = true
	} else {
		row.SecondWarmed = true
	}
	if row.FirstWarmed && row.SecondWarmed {
		species, appearance := "fox", "purple_fox"
		row.Species, row.Appearance, row.HatchedAt = &species, &appearance, &now
	}
	_, err := tx.ExecContext(ctx, `
		UPDATE couple_pets SET first_warmed=$2, second_warmed=$3, species=$4, appearance=$5, hatched_at=$6 WHERE id=$1
	`, row.ID, row.FirstWarmed, row.SecondWarmed, row.Species, row.Appearance, row.HatchedAt)
	if err == nil && row.HatchedAt != nil {
		err = addPetAlbum(ctx, tx, row.ID, "hatch", domain.PetAlbumEntry{
			Kind: "hatch", ContentID: *row.Appearance, Title: "Вылупление", OccurredAt: *row.HatchedAt,
		})
	}
	return err
}

func recordPetCare(ctx context.Context, tx *sqlx.Tx, row *petRow, byFirstUser bool, day string, action domain.PetCareAction) (*domain.PetCareResult, error) {
	result := &domain.PetCareResult{Action: action}
	var inserted bool
	err := tx.GetContext(ctx, &inserted, `
		INSERT INTO couple_pet_care (pet_id, care_day, by_first_user, action) VALUES ($1, $2, $3, $4)
		ON CONFLICT DO NOTHING RETURNING true
	`, row.ID, day, byFirstUser, action)
	if errors.Is(err, sql.ErrNoRows) {
		return result, nil
	}
	if err != nil {
		return nil, err
	}

	// With the pair locked, the second participant's first action is the only bonus transition.
	var grantBonus bool
	err = tx.GetContext(ctx, &grantBonus, `
		SELECT count(*) FILTER (WHERE by_first_user = $3) = 1
			AND count(*) FILTER (WHERE by_first_user <> $3) > 0
		FROM couple_pet_care WHERE pet_id = $1 AND care_day = $2
	`, row.ID, day, byFirstUser)
	if err != nil {
		return nil, err
	}

	result.StarsAwarded = domain.PetCareActionReward
	if grantBonus {
		result.BonusStarsAwarded = domain.PetCareBonus
	}
	return result, creditPetStars(ctx, tx, row, result.StarsAwarded+result.BonusStarsAwarded)
}

func creditPetStars(ctx context.Context, tx *sqlx.Tx, row *petRow, stars int) error {
	return tx.GetContext(ctx, &row.Balance, `
		UPDATE couple_pets SET balance = balance + $2 WHERE id = $1 RETURNING balance
	`, row.ID, stars)
}

func legacyPetCareStarted(ctx context.Context, tx *sqlx.Tx, petID int64, day string) (bool, error) {
	var started bool
	err := tx.GetContext(ctx, &started, `
		SELECT EXISTS (SELECT 1 FROM couple_pet_care WHERE pet_id = $1 AND care_day = $2)
	`, petID, day)
	return started, err
}

func purchasePetItem(ctx context.Context, tx *sqlx.Tx, row *petRow, itemID string) error {
	var inserted bool
	err := tx.GetContext(ctx, &inserted, `
		INSERT INTO couple_pet_purchases (pet_id, item_id) VALUES ($1, $2)
		ON CONFLICT DO NOTHING RETURNING true
	`, row.ID, itemID)
	if errors.Is(err, sql.ErrNoRows) {
		return nil
	}
	if err != nil {
		return err
	}
	err = tx.GetContext(ctx, &row.Balance, `
		UPDATE couple_pets SET balance = balance - $2 WHERE id = $1 AND balance >= $2 RETURNING balance
	`, row.ID, domain.PetItemPrice(itemID))
	if errors.Is(err, sql.ErrNoRows) {
		return domain.ErrPetInsufficientStars
	}
	return err
}

func setPetResting(ctx context.Context, tx *sqlx.Tx, row *petRow, resting bool) error {
	if row.Resting == resting {
		return nil
	}
	if resting {
		var hasBed bool
		err := tx.GetContext(ctx, &hasBed, `SELECT EXISTS (
			SELECT 1 FROM couple_pet_purchases WHERE pet_id = $1 AND item_id = 'bed'
		)`, row.ID)
		if err != nil {
			return err
		}
		if !hasBed {
			return domain.ErrPetBedRequired
		}
	}
	_, err := tx.ExecContext(ctx, `UPDATE couple_pets SET resting = $2 WHERE id = $1`, row.ID, resting)
	if err == nil {
		row.Resting = resting
	}
	return err
}

func petState(ctx context.Context, tx *sqlx.Tx, pair domain.PetPair, byFirstUser bool, row *petRow, now time.Time, modern bool) (domain.PetState, error) {
	me, partner, seen := row.FirstWarmed, row.SecondWarmed, row.FirstHatchSeen
	if !byFirstUser {
		me, partner, seen = partner, me, row.SecondHatchSeen
	}
	pet := &domain.Pet{
		ID:      row.ID,
		Egg:     domain.PetEggStatus{Required: 2, WarmedByMe: me, WarmedByPartner: partner},
		Balance: row.Balance,
	}
	if me {
		pet.Egg.Progress++
	}
	if partner {
		pet.Egg.Progress++
	}
	if row.Species == nil {
		return domain.PetState{Status: domain.PetEgg, Pair: &pair, Pet: pet}, nil
	}

	pet.Hatch = &domain.PetHatch{Species: *row.Species, Appearance: *row.Appearance, Name: row.Name, Seen: seen}
	day, resetsAt := currentPetDay(now)
	care, legacyCareActive, err := loadPetCare(ctx, tx, row.ID, byFirstUser, day, resetsAt)
	if err != nil {
		return domain.PetState{}, err
	}
	pet.Care = &care
	if !legacyCareActive {
		mission, err := loadPetMission(ctx, tx, row.ID, day, resetsAt, modern)
		if err != nil {
			return domain.PetState{}, err
		}
		if mission.definition.Type == domain.PetMissionDinner || mission.firstAnswer != nil {
			pet.Mission = mission.view(byFirstUser, day, resetsAt)
		}
	}
	var purchases []string
	if err := tx.SelectContext(ctx, &purchases, `SELECT item_id FROM couple_pet_purchases WHERE pet_id = $1`, row.ID); err != nil {
		return domain.PetState{}, err
	}
	pet.Shop = domain.PetShop(row.Balance, purchases)
	pet.Home, err = loadPetHome(ctx, tx, row, byFirstUser, day, resetsAt, now, pet.Mission, legacyCareActive, modern)
	if err != nil {
		return domain.PetState{}, err
	}
	if !modern && pet.Mission != nil && pet.Mission.Dinner != nil && pet.Mission.Dinner.Compose != nil {
		pet.Mission = nil
	}
	return domain.PetState{Status: domain.PetHatched, Pair: &pair, Pet: pet}, nil
}

func loadPetCare(ctx context.Context, tx *sqlx.Tx, petID int64, byFirstUser bool, day string, resetsAt time.Time) (domain.PetCare, bool, error) {
	legacyCareActive, err := legacyPetCareStarted(ctx, tx, petID, day)
	if err != nil {
		return domain.PetCare{}, false, err
	}
	care := domain.PetCare{
		Day:            day,
		ResetsAt:       resetsAt,
		MyActions:      make([]domain.PetCareAction, 0, 3),
		PartnerActions: make([]domain.PetCareAction, 0, 3),
		ActionReward:   domain.PetCareActionReward,
		BonusReward:    domain.PetCareBonus,
		DailyMax:       domain.PetCareDailyMax,
	}
	if !legacyCareActive {
		return care, false, nil
	}
	var rows []struct {
		ByFirstUser bool                 `db:"by_first_user"`
		Action      domain.PetCareAction `db:"action"`
	}
	err = tx.SelectContext(ctx, &rows, `
		SELECT by_first_user, action FROM couple_pet_care WHERE pet_id = $1 AND care_day = $2 ORDER BY action
	`, petID, day)
	if err != nil {
		return domain.PetCare{}, false, err
	}
	care.StarsEarned = len(rows) * domain.PetCareActionReward
	for _, row := range rows {
		if row.ByFirstUser == byFirstUser {
			care.MyActions = append(care.MyActions, row.Action)
		} else {
			care.PartnerActions = append(care.PartnerActions, row.Action)
		}
	}
	care.BonusAwarded = len(care.MyActions) > 0 && len(care.PartnerActions) > 0
	if care.BonusAwarded {
		care.StarsEarned += care.BonusReward
	}
	return care, true, nil
}
