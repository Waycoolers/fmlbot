package domain

import (
	"errors"
	"slices"
	"time"
)

var (
	ErrPetMissionRequired        = errors.New("daily mission required")
	ErrPetLegacyCareActive       = errors.New("legacy care is active today")
	ErrPetMissionDayChanged      = errors.New("mission day changed")
	ErrPetMissionVariantChanged  = errors.New("mission variant changed")
	ErrPetMissionTurnTaken       = errors.New("mission turn already taken")
	ErrPetMissionTurnUnavailable = errors.New("mission turn unavailable")
	ErrPetMissionWrongAnswer     = errors.New("incorrect mission answer")
)

const (
	PetMissionTurnReward       = 10
	PetMissionCompletionReward = 20
	PetMissionDailyMax         = 2*PetMissionTurnReward + PetMissionCompletionReward
)

type PetMissionType string

const (
	PetMissionDinner  PetMissionType = "dinner"
	PetMissionLullaby PetMissionType = "lullaby"
)

type PetMission struct {
	Type             PetMissionType   `json:"type"`
	VariantID        string           `json:"variant_id"`
	Day              string           `json:"day"`
	ResetsAt         time.Time        `json:"resets_at"`
	CurrentTurn      *int             `json:"current_turn"`
	CanPlay          bool             `json:"can_play"`
	Turns            []PetMissionTurn `json:"turns"`
	Completed        bool             `json:"completed"`
	StarsEarned      int              `json:"stars_earned"`
	TurnReward       int              `json:"turn_reward"`
	CompletionReward int              `json:"completion_reward"`
	DailyMax         int              `json:"daily_max"`
	Dinner           *PetDinner       `json:"dinner,omitempty"`
	Lullaby          *PetLullaby      `json:"lullaby,omitempty"`
	ContentVersion   int              `json:"-"`
}

type PetMissionTurn struct {
	Turn   int              `json:"turn"`
	ByMe   bool             `json:"by_me"`
	Answer PetMissionAnswer `json:"answer"`
}

type PetMissionAnswer struct {
	RecipeID            string   `json:"recipe_id,omitempty"`
	BaseID              string   `json:"base_id,omitempty"`
	BaseIngredientIDs   []string `json:"base_ingredient_ids,omitempty"`
	ToppingIngredientID string   `json:"topping_ingredient_id,omitempty"`
	MethodID            string   `json:"method_id,omitempty"`
	AdditionID          string   `json:"addition_id,omitempty"`
	Notes               []string `json:"notes,omitempty"`
}

func (a PetMissionAnswer) Matches(other PetMissionAnswer) bool {
	return a.RecipeID == other.RecipeID && a.BaseID == other.BaseID &&
		samePetDinnerIngredients(a.BaseIngredientIDs, other.BaseIngredientIDs) &&
		a.MethodID == other.MethodID && a.AdditionID == other.AdditionID &&
		a.ToppingIngredientID == other.ToppingIngredientID && slices.Equal(a.Notes, other.Notes)
}

func samePetDinnerIngredients(a, b []string) bool {
	return slices.Equal(a, b) || (len(a) == 2 && len(b) == 2 && a[0] == b[1] && a[1] == b[0])
}

type PetMissionResult struct {
	Turn                   int `json:"turn"`
	StarsAwarded           int `json:"stars_awarded"`
	CompletionStarsAwarded int `json:"completion_stars_awarded"`
}

type PetMissionDefinition struct {
	Type           PetMissionType
	VariantID      string
	ContentVersion int
	dinner         *petDinnerVariant
	compose        *petComposeDinner
}

func (d PetMissionDefinition) IsCompose() bool { return d.compose != nil }

const lullabyVariantID = "bells_v1"

// Use the local calendar date as a UTC day number so zone offsets cannot affect the rotation.
func ScheduledPetMission(day time.Time, modern bool) PetMissionDefinition {
	year, month, date := day.Date()
	days := time.Date(year, month, date, 0, 0, 0, 0, time.UTC).Unix() / 86400
	if days&1 == 0 {
		return PetMissionDefinition{Type: PetMissionLullaby, VariantID: lullabyVariantID, ContentVersion: 1}
	}
	dinnerDayIndex := int((days - 1) / 2)
	if modern {
		n := len(petComposeDinners.active)
		return petComposeDinners.active[(dinnerDayIndex%n+n)%n]
	}
	i := (dinnerDayIndex%len(petDinnerVariants) + len(petDinnerVariants)) % len(petDinnerVariants)
	return dinnerMission(&petDinnerVariants[i])
}

func FindPetMissionDefinition(kind PetMissionType, variantID string) (PetMissionDefinition, bool) {
	if kind == PetMissionLullaby && variantID == lullabyVariantID {
		return PetMissionDefinition{Type: kind, VariantID: variantID, ContentVersion: 1}, true
	}
	if kind == PetMissionDinner {
		for i := range petDinnerVariants {
			if petDinnerVariants[i].id == variantID {
				return dinnerMission(&petDinnerVariants[i]), true
			}
		}
		definition, ok := petComposeDinners.byID[variantID]
		return definition, ok
	}
	return PetMissionDefinition{}, false
}

func (d PetMissionDefinition) Accepts(turn int, answer PetMissionAnswer, first *PetMissionAnswer) bool {
	if d.IsCompose() {
		return d.compose.accepts(turn, answer, first)
	}
	if answer.BaseID != "" || answer.MethodID != "" || answer.AdditionID != "" {
		return false
	}
	if d.Type == PetMissionDinner {
		return d.dinner.accepts(turn, answer, first)
	}
	if answer.RecipeID != "" || len(answer.BaseIngredientIDs) != 0 || answer.ToppingIngredientID != "" ||
		len(answer.Notes) != lullabyLength {
		return false
	}
	if turn == 2 {
		return first != nil && slices.Equal(answer.Notes, first.Notes)
	}
	distinct := make(map[string]struct{}, len(petBells))
	for _, note := range answer.Notes {
		if !slices.ContainsFunc(petBells[:], func(bell PetBell) bool { return bell.ID == note }) {
			return false
		}
		distinct[note] = struct{}{}
	}
	return len(distinct) >= lullabyDistinct
}

type PetLullaby struct {
	Bells            []PetBell `json:"bells"`
	SequenceLength   int       `json:"sequence_length"`
	MinDistinctBells int       `json:"min_distinct_bells"`
}

type PetBell struct {
	ID       string `json:"id"`
	Title    string `json:"title"`
	MIDINote int    `json:"midi_note"`
}

const (
	lullabyLength   = 4
	lullabyDistinct = 2
)

var petBells = [...]PetBell{
	{ID: "c5", Title: "До", MIDINote: 72},
	{ID: "d5", Title: "Ре", MIDINote: 74},
	{ID: "e5", Title: "Ми", MIDINote: 76},
	{ID: "g5", Title: "Соль", MIDINote: 79},
}

func PetLullabyDisplay() *PetLullaby {
	return &PetLullaby{
		Bells:            slices.Clone(petBells[:]),
		SequenceLength:   lullabyLength,
		MinDistinctBells: lullabyDistinct,
	}
}
