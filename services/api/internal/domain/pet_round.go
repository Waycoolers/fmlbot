package domain

import (
	"slices"
	"strings"
	"time"
	"unicode"
	"unicode/utf8"

	"github.com/Waycoolers/fmlbot/pkg/plans"
)

const (
	PetStory           = "story"
	PetQuiz            = "quiz"
	PetWalk            = "walk"
	PetLighthouse      = "lighthouse"
	PetQuizSameWave    = "same_wave"
	PetQuizGuess       = "guess_choice"
	PetQuizEvening     = "build_evening"
	PetRoundOpen       = "open"
	PetRoundGenerating = "generating"
	PetRoundFailed     = "generation_failed"
	PetRoundReady      = "ready"
)

type PetOption struct {
	ID    string `json:"id"`
	Label string `json:"label"`
}

type PetCard struct {
	ID      string      `json:"id"`
	Text    string      `json:"text"`
	Options []PetOption `json:"options"`
}

func (c PetCard) Option(id string) (string, bool) {
	for _, option := range c.Options {
		if option.ID == id {
			return option.Label, true
		}
	}
	return "", false
}

type PetRoundAnswer struct {
	CardID   string `json:"card_id"`
	OptionID string `json:"option_id,omitempty"`
	GuessID  string `json:"guess_id,omitempty"`
	Text     string `json:"text,omitempty"`
	Skipped  bool   `json:"skipped,omitempty"`
}

type PetRoundMove struct {
	Turn    int              `json:"turn"`
	ByMe    bool             `json:"by_me"`
	Answers []PetRoundAnswer `json:"answers,omitempty"`
}

type PetRoundSummary struct {
	ID             int64  `json:"id"`
	Kind           string `json:"kind"`
	Mode           string `json:"mode,omitempty"`
	ContentID      string `json:"content_id"`
	ContentVersion int    `json:"content_version"`
	Title          string `json:"title"`
	Day            string `json:"day,omitempty"`
	Status         string `json:"status"`
	CurrentTurn    *int   `json:"current_turn"`
	CanPlay        bool   `json:"can_play"`
}

type PetRoundView struct {
	PetRoundSummary
	Premise            string          `json:"premise,omitempty"`
	ChapterID          string          `json:"chapter_id,omitempty"`
	ChapterTitle       string          `json:"chapter_title,omitempty"`
	Scene              string          `json:"scene,omitempty"`
	Cards              []PetCard       `json:"cards"`
	Moves              []PetRoundMove  `json:"moves"`
	Result             *PetRoundResult `json:"result,omitempty"`
	CanRetryGeneration bool            `json:"can_retry_generation"`
}

type PetRoundResult struct {
	Story    *PetStoryText `json:"story,omitempty"`
	Quiz     *PetQuizScore `json:"quiz,omitempty"`
	PlanCard *plans.Card   `json:"plan_card,omitempty"`
	Outcome  *PetOutcome   `json:"outcome,omitempty"`
}

type PetOutcome struct {
	ID            string `json:"id"`
	Title         string `json:"title"`
	Text          string `json:"text"`
	SouvenirID    string `json:"souvenir_id"`
	SouvenirTitle string `json:"souvenir_title"`
}

type PetQuizScore struct {
	Compared       int           `json:"compared"`
	Matches        int           `json:"matches"`
	MyCorrect      int           `json:"my_correct"`
	PartnerCorrect int           `json:"partner_correct"`
	Cards          []PetQuizPair `json:"cards"`
}

type PetQuizPair struct {
	CardID          string `json:"card_id"`
	MyOptionID      string `json:"my_option_id"`
	PartnerOptionID string `json:"partner_option_id"`
	MyGuessID       string `json:"my_guess_id,omitempty"`
	PartnerGuessID  string `json:"partner_guess_id,omitempty"`
	MyCorrect       *bool  `json:"my_correct,omitempty"`
	PartnerCorrect  *bool  `json:"partner_correct,omitempty"`
}

type PetRoundReceipt struct {
	Turn         int `json:"turn"`
	StarsAwarded int `json:"stars_awarded"`
}

type PetStoryPrompt struct {
	Pairs []PetStoryDetail `json:"pairs"`
}

type PetStoryDetail struct {
	Question string `json:"question"`
	Answer   string `json:"answer"`
}

const PetStoryTimeout = 200 * time.Second

type PetStoryText struct {
	Title string `json:"title"`
	Text  string `json:"text"`
}

func (s PetStoryText) Valid() bool {
	return validPetText(s.Title, 80) && validPetText(s.Text, 3600)
}

type PetStoryJob struct {
	RoundID int64
	Attempt int64
	Prompt  PetStoryPrompt
}

func validPetText(text string, max int) bool {
	return strings.TrimSpace(text) != "" && utf8.RuneCountInString(text) <= max
}

// Normalize by card order so an identical block can be retried after a lost response.
func NormalizePetAnswers(kind, mode string, cards []PetCard, answers []PetRoundAnswer) ([]PetRoundAnswer, bool) {
	if len(answers) != len(cards) {
		return nil, false
	}
	ordered := make([]PetRoundAnswer, 0, len(cards))
	for _, card := range cards {
		index := slices.IndexFunc(answers, func(a PetRoundAnswer) bool { return a.CardID == card.ID })
		if index == -1 {
			return nil, false
		}
		a := answers[index]
		a.Text = strings.TrimSpace(a.Text)
		if a.Skipped {
			if kind != PetQuiz || a.OptionID != "" || a.GuessID != "" || a.Text != "" {
				return nil, false
			}
		} else if kind == PetStory && a.Text != "" {
			if a.OptionID != "" || a.GuessID != "" || !validPetText(a.Text, 160) || strings.ContainsFunc(a.Text, unicode.IsControl) {
				return nil, false
			}
		} else {
			if _, ok := card.Option(a.OptionID); !ok || a.Text != "" {
				return nil, false
			}
			if mode == PetQuizGuess {
				if _, ok := card.Option(a.GuessID); !ok {
					return nil, false
				}
			} else if a.GuessID != "" {
				return nil, false
			}
		}
		ordered = append(ordered, a)
	}
	return ordered, true
}

func ComparePetQuiz(mine, partner []PetRoundAnswer, guess bool) *PetQuizScore {
	score := &PetQuizScore{Cards: make([]PetQuizPair, 0, len(mine))}
	for i, own := range mine {
		other := partner[i]
		if own.Skipped || other.Skipped {
			continue
		}
		entry := PetQuizPair{CardID: own.CardID, MyOptionID: own.OptionID, PartnerOptionID: other.OptionID}
		score.Compared++
		if own.OptionID == other.OptionID {
			score.Matches++
		}
		if guess {
			myCorrect, partnerCorrect := own.GuessID == other.OptionID, other.GuessID == own.OptionID
			entry.MyGuessID, entry.PartnerGuessID = own.GuessID, other.GuessID
			entry.MyCorrect, entry.PartnerCorrect = &myCorrect, &partnerCorrect
			if myCorrect {
				score.MyCorrect++
			}
			if partnerCorrect {
				score.PartnerCorrect++
			}
		}
		score.Cards = append(score.Cards, entry)
	}
	return score
}
