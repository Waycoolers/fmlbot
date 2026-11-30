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

	"github.com/Waycoolers/fmlbot/services/api/internal/domain"
	"github.com/jmoiron/sqlx"
)

type petRoundMove struct {
	ByFirstUser bool                    `json:"by_first_user"`
	Answers     []domain.PetRoundAnswer `json:"answers"`
}

type petRoundRow struct {
	ID             int64      `db:"id"`
	PetID          int64      `db:"pet_id"`
	Kind           string     `db:"kind"`
	Day            string     `db:"offer_day"`
	ContentID      string     `db:"content_id"`
	ContentVersion int        `db:"content_version"`
	CompletedAt    *time.Time `db:"completed_at"`
	Generation     string     `db:"generation_status"`
	Attempt        int64      `db:"generation_attempt"`
	SnapshotJSON   []byte     `db:"snapshot"`
	MovesJSON      []byte     `db:"moves"`
	ResultJSON     []byte     `db:"result"`

	Spec   domain.PetRoundSpec
	Moves  []petRoundMove
	Result *domain.PetRoundResult
}

const petRoundColumns = `id, pet_id, kind, COALESCE(to_char(offer_day,'YYYY-MM-DD'),'') AS offer_day,
	content_id, content_version, completed_at, generation_status, generation_attempt, snapshot, moves, result`

func (r *petRoundRow) decode() error {
	if err := json.Unmarshal(r.SnapshotJSON, &r.Spec); err != nil {
		return err
	}
	if err := json.Unmarshal(r.MovesJSON, &r.Moves); err != nil {
		return err
	}
	if r.ResultJSON != nil {
		return json.Unmarshal(r.ResultJSON, &r.Result)
	}
	return nil
}

func getPetRound(ctx context.Context, tx *sqlx.Tx, petID, id int64) (*petRoundRow, error) {
	var round petRoundRow
	err := tx.GetContext(ctx, &round, `SELECT `+petRoundColumns+` FROM couple_pet_rounds WHERE pet_id=$1 AND id=$2`, petID, id)
	if errors.Is(err, sql.ErrNoRows) {
		return nil, domain.ErrPetRoundChanged
	}
	if err != nil {
		return nil, err
	}
	return &round, round.decode()
}

func getPetRoundForOffer(ctx context.Context, tx *sqlx.Tx, petID int64, kind, day string) (*petRoundRow, error) {
	var round petRoundRow
	err := tx.GetContext(ctx, &round, `SELECT `+petRoundColumns+` FROM couple_pet_rounds
		WHERE pet_id=$1 AND kind=$2 AND offer_day IS NOT DISTINCT FROM NULLIF($3,'')::date`, petID, kind, day)
	if err != nil {
		return nil, err
	}
	return &round, round.decode()
}

func recentPetRounds(ctx context.Context, tx *sqlx.Tx, petID int64, day string) ([]petRoundRow, error) {
	var rounds []petRoundRow
	err := tx.SelectContext(ctx, &rounds, `SELECT `+petRoundColumns+` FROM couple_pet_rounds
		WHERE pet_id=$1 AND (completed_at IS NULL OR offer_day=$2 OR generation_status IN ('pending','working','failed')
			OR id IN (SELECT DISTINCT ON (kind) id FROM couple_pet_rounds WHERE pet_id=$1 AND completed_at IS NOT NULL ORDER BY kind, id DESC))
		ORDER BY id DESC`, petID, day)
	if err != nil {
		return nil, err
	}
	for i := range rounds {
		if err := rounds[i].decode(); err != nil {
			return nil, err
		}
	}
	return rounds, nil
}

func insertPetRound(ctx context.Context, tx *sqlx.Tx, petID int64, offer domain.PetOffer, spec domain.PetRoundSpec) (*petRoundRow, error) {
	snapshot, err := json.Marshal(spec)
	if err != nil {
		return nil, err
	}
	round := &petRoundRow{PetID: petID, Kind: offer.Kind, Day: offer.Day, ContentID: offer.ContentID, ContentVersion: offer.ContentVersion, Spec: spec}
	err = tx.GetContext(ctx, &round.ID, `
		INSERT INTO couple_pet_rounds (pet_id,kind,offer_day,content_id,content_version,snapshot)
		VALUES ($1,$2,NULLIF($3,'')::date,$4,$5,$6::jsonb) RETURNING id
	`, petID, offer.Kind, offer.Day, offer.ContentID, offer.ContentVersion, string(snapshot))
	return round, err
}

func (r *petsRepo) GetPetRound(ctx context.Context, userID, petID, roundID int64) (domain.PetRoundView, error) {
	tx, err := r.db.BeginTxx(ctx, &sql.TxOptions{ReadOnly: true, Isolation: sql.LevelRepeatableRead})
	if err != nil {
		return domain.PetRoundView{}, err
	}
	defer tx.Rollback()
	byFirst, err := readPairedPet(ctx, tx, userID, petID)
	if err != nil {
		return domain.PetRoundView{}, err
	}
	round, err := getPetRound(ctx, tx, petID, roundID)
	if err != nil {
		return domain.PetRoundView{}, err
	}
	return *round.view(byFirst), nil
}

func (r petRoundRow) choices() []string {
	out := make([]string, 0, len(r.Moves))
	for _, move := range r.Moves {
		out = append(out, move.Answers[0].OptionID)
	}
	return out
}

func (r petRoundRow) summary(byFirst bool) domain.PetRoundSummary {
	s := domain.PetRoundSummary{
		ID: r.ID, Kind: r.Kind, Mode: r.Spec.Mode, Day: r.Day,
		ContentID: r.ContentID, ContentVersion: r.ContentVersion, Title: r.Spec.Title, Status: domain.PetRoundOpen,
	}
	if r.CompletedAt == nil {
		turn := len(r.Moves) + 1
		s.CurrentTurn = &turn
		s.CanPlay = turn%2 == 1 || r.Moves[len(r.Moves)-1].ByFirstUser != byFirst
		return s
	}
	switch r.Generation {
	case "pending", "working":
		s.Status = domain.PetRoundGenerating
	case "failed":
		s.Status = domain.PetRoundFailed
	default:
		s.Status = domain.PetRoundReady
	}
	return s
}

func (r petRoundRow) view(byFirst bool) *domain.PetRoundView {
	v := &domain.PetRoundView{
		PetRoundSummary: r.summary(byFirst), Premise: r.Spec.Premise, Result: r.Result,
		CanRetryGeneration: r.Generation == "failed", Moves: make([]domain.PetRoundMove, 0, len(r.Moves)), Cards: []domain.PetCard{},
	}
	journey := len(r.Spec.Chapters) > 0
	choices := r.choices()
	ownTurn := 0
	for i, move := range r.Moves {
		m := domain.PetRoundMove{Turn: i + 1, ByMe: move.ByFirstUser == byFirst}
		if m.ByMe {
			ownTurn = i + 1
		}
		if journey || (r.Kind == domain.PetStory && v.Status == domain.PetRoundReady) ||
			(m.ByMe && (r.Kind != domain.PetQuiz || r.CompletedAt == nil)) {
			m.Answers = move.Answers
		}
		v.Moves = append(v.Moves, m)
	}
	if v.CurrentTurn != nil && (v.CanPlay || journey) {
		v.Cards = r.Spec.Cards(*v.CurrentTurn, choices)
	} else if ownTurn != 0 {
		v.Cards = r.Spec.Cards(ownTurn, choices)
	}
	if r.Kind == domain.PetStory && v.Status == domain.PetRoundReady {
		v.Cards = append(slices.Clone(r.Spec.Blocks[0]), r.Spec.Blocks[1]...)
	}
	if r.Kind == domain.PetQuiz && r.CompletedAt != nil {
		if r.Spec.Mode == domain.PetQuizEvening {
			v.Cards = append(slices.Clone(r.Spec.Blocks[0]), r.Spec.Blocks[1]...)
		} else {
			mine, other := r.Moves[0], r.Moves[1]
			if mine.ByFirstUser != byFirst {
				mine, other = other, mine
			}
			v.Result = &domain.PetRoundResult{
				Quiz: domain.ComparePetQuiz(mine.Answers, other.Answers, r.Spec.Mode == domain.PetQuizGuess),
			}
		}
	}
	if journey {
		chapterIndex := len(r.Spec.Chapters) - 1
		if v.CurrentTurn != nil {
			chapterIndex = (*v.CurrentTurn - 1) / 2
		}
		chapter := r.Spec.Chapters[chapterIndex]
		v.ChapterID, v.ChapterTitle, v.Scene = chapter.ID, chapter.Title, chapter.Scene
		if chapterIndex > 0 {
			if intro := chapter.Arrive[choices[chapterIndex*2-1]]; intro != "" {
				v.Scene = intro + " " + v.Scene
			}
		}
	}
	return v
}

func playPetRound(ctx context.Context, tx *sqlx.Tx, pet *petRow, byFirst bool, now time.Time, update domain.PetUpdate) (*petRoundRow, *domain.PetRoundReceipt, error) {
	round, err := getPetRound(ctx, tx, pet.ID, update.RoundID)
	if err != nil {
		return nil, nil, err
	}
	receipt := &domain.PetRoundReceipt{Turn: update.Turn}
	if update.Turn <= len(round.Moves) {
		saved := round.Moves[update.Turn-1]
		answers, ok := domain.NormalizePetAnswers(round.Kind, round.Spec.Mode, round.Spec.Cards(update.Turn, round.choices()), update.Answers)
		if saved.ByFirstUser == byFirst && ok && slices.Equal(saved.Answers, answers) {
			return round, receipt, nil
		}
		return nil, nil, domain.ErrPetMissionTurnTaken
	}
	projected := round.summary(byFirst)
	if projected.CurrentTurn == nil || *projected.CurrentTurn != update.Turn || !projected.CanPlay {
		return nil, nil, domain.ErrPetMissionTurnUnavailable
	}
	answers, ok := domain.NormalizePetAnswers(round.Kind, round.Spec.Mode, round.Spec.Cards(update.Turn, round.choices()), update.Answers)
	if !ok {
		return nil, nil, domain.ErrPetMissionWrongAnswer
	}
	round.Moves = append(round.Moves, petRoundMove{ByFirstUser: byFirst, Answers: answers})
	receipt.StarsAwarded = round.Spec.TurnStars
	if update.Turn == round.Spec.Turns() {
		round.CompletedAt = &now
		receipt.StarsAwarded += round.Spec.CompletionStars
		if err := completePetRound(ctx, tx, round, now); err != nil {
			return nil, nil, err
		}
	}
	if err := savePetRound(ctx, tx, round); err != nil {
		return nil, nil, err
	}
	if receipt.StarsAwarded > 0 {
		if err := creditPetStars(ctx, tx, pet, receipt.StarsAwarded); err != nil {
			return nil, nil, err
		}
	}
	return round, receipt, nil
}

func savePetRound(ctx context.Context, tx *sqlx.Tx, round *petRoundRow) error {
	moves, err := json.Marshal(round.Moves)
	if err != nil {
		return err
	}
	var result *string
	if round.Result != nil {
		encoded, err := json.Marshal(round.Result)
		if err != nil {
			return err
		}
		value := string(encoded)
		result = &value
	}
	_, err = tx.ExecContext(ctx, `UPDATE couple_pet_rounds SET moves=$2::jsonb, result=$3::jsonb,
		completed_at=$4, generation_status=$5 WHERE id=$1`,
		round.ID, string(moves), result, round.CompletedAt, round.Generation)
	return err
}

func completePetRound(ctx context.Context, tx *sqlx.Tx, round *petRoundRow, now time.Time) error {
	key := "round:" + strconv.FormatInt(round.ID, 10)
	if round.Spec.ActivityID != "" {
		if err := recordPetActivity(ctx, tx, round.PetID, key, round.Spec.ActivityID, now); err != nil {
			return err
		}
	}
	switch round.Kind {
	case domain.PetStory:
		round.Generation = "pending"
	case domain.PetQuiz:
		first, second := round.Moves[0].Answers, round.Moves[1].Answers
		if round.Spec.Mode == domain.PetQuizEvening {
			round.Result = &domain.PetRoundResult{}
			if !first[0].Skipped && !second[0].Skipped {
				idea := round.Spec.Ideas[first[0].OptionID+"|"+second[0].OptionID]
				round.Result.PlanCard = &idea
			}
		} else if reward := round.Spec.MatchSouvenir; reward != nil && domain.ComparePetQuiz(first, second, false).Matches >= 4 {
			return savePetSouvenir(ctx, tx, round, "quiz_reward:"+reward.ID, *reward, "", now)
		}
	case domain.PetWalk, domain.PetLighthouse:
		choices := round.choices()
		trigger := choices[0]
		if round.Kind == domain.PetLighthouse {
			trigger = choices[2]
		}
		outcome, ok := round.Spec.Endings[trigger+"|"+choices[len(choices)-1]]
		if !ok {
			return fmt.Errorf("missing ending for pet round %d", round.ID)
		}
		round.Result = &domain.PetRoundResult{Outcome: &outcome}
		if err := addPetAlbum(ctx, tx, round.PetID, key, domain.PetAlbumEntry{
			Kind: "journey", ContentID: round.ContentID, Title: outcome.Title, Text: outcome.Text,
			OccurredAt: now, RoundID: &round.ID, OutcomeID: outcome.ID,
		}); err != nil {
			return err
		}
		if err := savePetSouvenir(ctx, tx, round, key+":"+outcome.SouvenirID, domain.PetSouvenir{
			ID: outcome.SouvenirID, Title: outcome.SouvenirTitle, Text: outcome.Text,
		}, outcome.ID, now); err != nil {
			return err
		}
		if round.Spec.Extra != nil {
			return savePetSouvenir(ctx, tx, round, key+":"+round.Spec.Extra.ID, *round.Spec.Extra, outcome.ID, now)
		}
	}
	return nil
}

func savePetSouvenir(ctx context.Context, tx *sqlx.Tx, round *petRoundRow, key string, gift domain.PetSouvenir, outcome string, now time.Time) error {
	return addPetAlbum(ctx, tx, round.PetID, key, domain.PetAlbumEntry{
		Kind: "souvenir", ContentID: gift.ID, Title: gift.Title, Text: gift.Text,
		OccurredAt: now, RoundID: &round.ID, OutcomeID: outcome, OnShelf: true,
	})
}
