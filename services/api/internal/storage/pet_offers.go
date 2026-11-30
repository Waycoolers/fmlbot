package storage

import (
	"context"
	"database/sql"
	"errors"
	"slices"
	"sort"
	"time"

	"github.com/Waycoolers/fmlbot/services/api/internal/domain"
	"github.com/jmoiron/sqlx"
)

func petCalendarIndex(date time.Time, length int, stride int64) int {
	y, m, d := date.Date()
	day := time.Date(y, m, d, 0, 0, 0, 0, time.UTC).Unix() / 86400 / stride
	return int((day%int64(length) + int64(length)) % int64(length))
}

func petStoryOffer(day string, date time.Time) (domain.PetOffer, domain.PetRoundSpec) {
	content := domain.PetContent
	story := content.Stories[petCalendarIndex(date, len(content.Stories), 2)]
	return domain.PetOffer{
			Kind: domain.PetStory, ContentID: story.ID, ContentVersion: content.Version,
			Title: story.Title, Day: day, Available: true,
		}, domain.PetRoundSpec{
			Title: story.Title, Premise: story.Premise, Blocks: story.Blocks, ActivityID: domain.PetStory,
			TurnStars: domain.PetMissionTurnReward, CompletionStars: domain.PetMissionCompletionReward,
		}
}

func petAgeAt(pet *petRow, at time.Time) domain.PetAge {
	if pet.AdultAt != nil && !pet.AdultAt.After(at) {
		return domain.PetAdult
	}
	if pet.GrownAt != nil && !pet.GrownAt.After(at) {
		return domain.PetGrown
	}
	return domain.PetBaby
}

func petQuizOffer(day string, date time.Time, age domain.PetAge) (domain.PetOffer, domain.PetRoundSpec, []domain.PetCard) {
	content := domain.PetContent
	modes := [...]string{domain.PetQuizSameWave, domain.PetQuizGuess, domain.PetQuizEvening}
	mode := modes[petCalendarIndex(date, len(modes), 1)]
	offer := domain.PetOffer{Kind: domain.PetQuiz, Mode: mode, ContentVersion: content.Version, Day: day, Available: true}
	spec := domain.PetRoundSpec{Mode: mode, ActivityID: mode}
	if mode == domain.PetQuizEvening {
		offer.ContentID, offer.Title = content.Evening.ID, content.Evening.Title
		spec.Title, spec.Blocks, spec.Ideas = offer.Title, content.Evening.Blocks, content.Evening.Ideas
		return offer, spec, nil
	}
	var eligible []domain.PetDeck
	for _, deck := range content.Decks {
		if age.Allows(deck.MinAge) {
			eligible = append(eligible, deck)
		}
	}
	deck := eligible[petCalendarIndex(date, len(eligible), 3)]
	offer.ContentID, offer.Title = deck.ID, deck.Title
	spec.Title = deck.Title
	if mode == domain.PetQuizSameWave && deck.MinAge == domain.PetBaby {
		spec.MatchSouvenir = &domain.PetSouvenir{
			ID: "star_garland", Title: "Гирлянда из двух звёзд",
			Text: "Вы совпали не менее чем в четырёх ответах лёгкого квиза.",
		}
	}
	return offer, spec, deck.Cards
}

func petJourneyOffer(kind string, age domain.PetAge) (domain.PetOffer, domain.PetRoundSpec) {
	journey, minAge := domain.PetContent.Walk, domain.PetGrown
	if kind == domain.PetLighthouse {
		journey, minAge = domain.PetContent.Lighthouse, domain.PetAdult
	}
	offer := domain.PetOffer{
		Kind: kind, ContentID: journey.ID, ContentVersion: domain.PetContent.Version,
		Title: journey.Title, Available: age.Allows(minAge),
	}
	if !offer.Available {
		offer.Reason = "age_locked"
	}
	activityID := domain.PetWalk
	if kind == domain.PetLighthouse {
		activityID = ""
	}
	return offer, journey.Spec(activityID)
}

func samePetOffer(offer domain.PetOffer, update domain.PetUpdate) bool {
	return offer.Kind == update.Kind && offer.ContentID == update.ContentID &&
		offer.ContentVersion == update.ContentVersion && offer.Day == update.Day
}

func loadPetHome(ctx context.Context, tx *sqlx.Tx, pet *petRow, byFirstUser bool, day string, resetsAt, now time.Time, mission *domain.PetMission, legacyCareActive, modern bool) (*domain.PetHome, error) {
	growth, err := refreshPetGrowth(ctx, tx, pet, byFirstUser, now)
	if err != nil {
		return nil, err
	}
	care, err := petStrokeStatus(ctx, tx, pet.ID, day, byFirstUser)
	if err != nil {
		return nil, err
	}
	shelf, err := petShelf(ctx, tx, pet.ID)
	if err != nil {
		return nil, err
	}
	rounds, err := recentPetRounds(ctx, tx, pet.ID, day)
	if err != nil {
		return nil, err
	}
	home := &domain.PetHome{
		Day: day, ResetsAt: resetsAt, LegacyCareActive: legacyCareActive, Care: care, Resting: pet.Resting, Shelf: shelf, Map: "missing",
		Offers: make([]domain.PetOffer, 0, 4), Rounds: make([]domain.PetRoundSummary, 0, len(rounds)),
		Decks: make([]domain.PetDeckView, 0, len(domain.PetContent.Decks)),
	}
	if modern {
		home.Age = growth.Age
		at := growth.AdultAt
		if at == nil {
			at = growth.GrownAt
		}
		if at != nil {
			home.GrowthEvent = &domain.PetGrowthEvent{Age: growth.Age, OccurredAt: *at}
		}
		home.LastStory, err = latestPetStory(ctx, tx, pet.ID)
		if err != nil {
			return nil, err
		}
	} else {
		home.Growth = &growth
	}
	for _, deck := range domain.PetContent.Decks {
		home.Decks = append(home.Decks, domain.PetDeckView{
			ID: deck.ID, Title: deck.Title, MinAge: deck.MinAge, AdultOnly: deck.AdultOnly, Available: growth.Age.Allows(deck.MinAge),
		})
	}
	for _, round := range rounds {
		home.Rounds = append(home.Rounds, round.summary(byFirstUser))
	}
	date := resetsAt.AddDate(0, 0, -1)
	if mission != nil {
		title := "Ужин вдвоём"
		if mission.Type == domain.PetMissionLullaby {
			title = "Колыбельная"
		}
		offer := domain.PetOffer{Kind: string(mission.Type), Title: title, ContentID: mission.VariantID, ContentVersion: mission.ContentVersion, Day: day, Available: !mission.Completed}
		if mission.Completed {
			offer.Reason = "completed"
		}
		if !modern && mission.Dinner != nil && mission.Dinner.Compose != nil {
			offer.Available, offer.Reason = false, "client_update_required"
		}
		home.Offers = append(home.Offers, offer)
	} else if !legacyCareActive {
		offer, _ := petStoryOffer(day, date)
		home.Offers = append(home.Offers, petOfferWithRound(offer, rounds))
	}
	quiz, _, _ := petQuizOffer(day, date, petAgeAt(pet, date))
	quiz = petOfferWithRound(quiz, rounds)
	if quiz.RoundID == 0 {
		for _, round := range rounds {
			if round.Kind == domain.PetQuiz && round.CompletedAt == nil {
				quiz.Available, quiz.Reason = false, "quiz_open"
				break
			}
		}
	}
	home.Offers = append(home.Offers, quiz)
	for _, kind := range []string{domain.PetWalk, domain.PetLighthouse} {
		offer, _ := petJourneyOffer(kind, growth.Age)
		home.Offers = append(home.Offers, petOfferWithRound(offer, rounds))
	}
	if growth.WalkDone {
		home.Map = "fragment"
		if growth.Age == domain.PetAdult {
			home.Map = "route"
		}
	}
	return home, nil
}

func petOfferWithRound(offer domain.PetOffer, rounds []petRoundRow) domain.PetOffer {
	for _, round := range rounds {
		if round.Kind == offer.Kind && round.Day == offer.Day {
			offer.Mode, offer.Title = round.Spec.Mode, round.Spec.Title
			offer.ContentID, offer.ContentVersion, offer.RoundID = round.ContentID, round.ContentVersion, round.ID
			offer.Available, offer.Reason = false, "already_started"
			if round.CompletedAt != nil {
				offer.Reason = "completed"
			}
			return offer
		}
	}
	return offer
}

func startPetRound(ctx context.Context, tx *sqlx.Tx, pet *petRow, day string, resetsAt, now time.Time, update domain.PetUpdate) (*petRoundRow, error) {
	if (update.Kind == domain.PetStory || update.Kind == domain.PetQuiz) && update.Day != day {
		return nil, domain.ErrPetOfferChanged
	}
	round, err := getPetRoundForOffer(ctx, tx, pet.ID, update.Kind, update.Day)
	if err == nil {
		if round.ContentID == update.ContentID && round.ContentVersion == update.ContentVersion {
			return round, nil
		}
		return nil, domain.ErrPetOfferChanged
	}
	if !errors.Is(err, sql.ErrNoRows) {
		return nil, err
	}
	date := resetsAt.AddDate(0, 0, -1)
	var offer domain.PetOffer
	var spec domain.PetRoundSpec
	switch update.Kind {
	case domain.PetStory:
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
		if mission.definition.Type != domain.PetMissionLullaby || mission.firstAnswer != nil {
			return nil, domain.ErrPetOfferChanged
		}
		offer, spec = petStoryOffer(day, date)
	case domain.PetQuiz:
		for _, deck := range domain.PetContent.Decks {
			if deck.ID == update.ContentID && !petAge(*pet).Allows(deck.MinAge) {
				return nil, domain.ErrPetDeckLocked
			}
		}
		var open bool
		err := tx.GetContext(ctx, &open, `SELECT EXISTS (SELECT 1 FROM couple_pet_rounds WHERE pet_id=$1 AND kind='quiz' AND completed_at IS NULL)`, pet.ID)
		if err != nil {
			return nil, err
		}
		if open {
			return nil, domain.ErrPetQuizOpen
		}
		var cards []domain.PetCard
		offer, spec, cards = petQuizOffer(day, date, petAgeAt(pet, date))
		if samePetOffer(offer, update) && cards != nil {
			selected, err := selectPetQuizCards(ctx, tx, pet.ID, offer.ContentID, cards, now)
			if err != nil {
				return nil, err
			}
			spec.Blocks = [][]domain.PetCard{selected, selected}
		}
	case domain.PetWalk, domain.PetLighthouse:
		offer, spec = petJourneyOffer(update.Kind, petAge(*pet))
		if !offer.Available {
			return nil, domain.ErrPetAgeLocked
		}
	}
	if !samePetOffer(offer, update) {
		return nil, domain.ErrPetOfferChanged
	}
	return insertPetRound(ctx, tx, pet.ID, offer, spec)
}

func selectPetQuizCards(ctx context.Context, tx *sqlx.Tx, petID int64, deckID string, cards []domain.PetCard, now time.Time) ([]domain.PetCard, error) {
	var rows []struct {
		ID     string    `db:"card_id"`
		SeenAt time.Time `db:"seen_at"`
	}
	err := tx.SelectContext(ctx, &rows, `SELECT card_id, seen_at FROM couple_pet_seen_cards WHERE pet_id=$1 AND deck_id=$2`, petID, deckID)
	if err != nil {
		return nil, err
	}
	seen := make(map[string]time.Time, len(rows))
	for _, row := range rows {
		seen[row.ID] = row.SeenAt
	}
	selected := slices.Clone(cards)
	sort.SliceStable(selected, func(i, j int) bool {
		return seen[selected[i].ID].Before(seen[selected[j].ID])
	})
	selected = selected[:5]
	for _, card := range selected {
		if _, err := tx.ExecContext(ctx, `INSERT INTO couple_pet_seen_cards (pet_id, deck_id, card_id, seen_at)
			VALUES ($1,$2,$3,$4) ON CONFLICT (pet_id,deck_id,card_id) DO UPDATE SET seen_at=EXCLUDED.seen_at`,
			petID, deckID, card.ID, now); err != nil {
			return nil, err
		}
	}
	return selected, nil
}
