package domain

import (
	"errors"
	"slices"
	"time"
)

var (
	ErrPetOfferChanged  = errors.New("pet offer changed")
	ErrPetRoundChanged  = errors.New("pet round changed")
	ErrPetDeckLocked    = errors.New("pet deck locked")
	ErrPetAgeLocked     = errors.New("pet age locked")
	ErrPetQuizOpen      = errors.New("pet quiz already open")
	ErrPetAlbumEntry    = errors.New("pet album entry not found")
	ErrPetStoryNotReady = errors.New("pet story has no accepted ending yet")
)

type PetAge string

const (
	PetBaby  PetAge = "baby"
	PetGrown PetAge = "grown"
	PetAdult PetAge = "adult"
)

func (a PetAge) Allows(minAge PetAge) bool {
	switch minAge {
	case PetBaby:
		return true
	case PetGrown:
		return a == PetGrown || a == PetAdult
	case PetAdult:
		return a == PetAdult
	default:
		return false
	}
}

var petFavorites = [...]string{"dinner", "story", "same_wave", "guess_choice", "build_evening"}

func IsPetFavorite(id string) bool { return slices.Contains(petFavorites[:], id) }
func PetFavoriteOptions() []string { return slices.Clone(petFavorites[:]) }

type PetHome struct {
	Day              string            `json:"day"`
	ResetsAt         time.Time         `json:"resets_at"`
	LegacyCareActive bool              `json:"legacy_care_active"`
	Care             PetStrokeStatus   `json:"care"`
	Growth           *PetGrowth        `json:"growth,omitempty"`
	Age              PetAge            `json:"age,omitempty"`
	GrowthEvent      *PetGrowthEvent   `json:"growth_event,omitempty"`
	Resting          bool              `json:"resting"`
	LastStory        *PetStoryLink     `json:"last_story,omitempty"`
	Offers           []PetOffer        `json:"offers"`
	Rounds           []PetRoundSummary `json:"rounds"`
	Decks            []PetDeckView     `json:"decks"`
	Shelf            []PetAlbumEntry   `json:"shelf"`
	Map              string            `json:"map"`
}

type PetGrowthEvent struct {
	Age        PetAge    `json:"age"`
	OccurredAt time.Time `json:"occurred_at"`
}

type PetStoryLink struct {
	RoundID int64  `json:"round_id" db:"round_id"`
	Title   string `json:"title" db:"title"`
}

type PetStrokeStatus struct {
	StrokedByMe      bool `json:"stroked_by_me"`
	StrokedByPartner bool `json:"stroked_by_partner"`
	Completed        bool `json:"completed"`
}

type PetProgress struct {
	Done     int `json:"done"`
	Required int `json:"required"`
}

type PetFavorites struct {
	Mine        string   `json:"mine"`
	Partner     string   `json:"partner"`
	MineDone    bool     `json:"mine_done"`
	PartnerDone bool     `json:"partner_done"`
	Options     []string `json:"options"`
}

type PetGrowth struct {
	Age           PetAge       `json:"age"`
	HatchedAt     time.Time    `json:"hatched_at"`
	GrowNotBefore time.Time    `json:"grow_not_before"`
	GrownAt       *time.Time   `json:"grown_at,omitempty"`
	AdultAt       *time.Time   `json:"adult_at,omitempty"`
	Activities    PetProgress  `json:"activities"`
	CareDays      PetProgress  `json:"care_days"`
	WalkDone      bool         `json:"walk_done"`
	Favorites     PetFavorites `json:"favorites"`
}

type PetOffer struct {
	Kind           string `json:"kind"`
	Mode           string `json:"mode,omitempty"`
	ContentID      string `json:"content_id"`
	ContentVersion int    `json:"content_version"`
	Title          string `json:"title"`
	Day            string `json:"day,omitempty"`
	Available      bool   `json:"available"`
	Reason         string `json:"reason,omitempty"`
	RoundID        int64  `json:"round_id,omitempty"`
}

type PetDeckView struct {
	ID        string `json:"id"`
	Title     string `json:"title"`
	MinAge    PetAge `json:"min_age"`
	AdultOnly bool   `json:"adult_only"`
	Available bool   `json:"available"`
}

type PetAlbumEntry struct {
	ID         int64     `json:"id" db:"id"`
	Kind       string    `json:"kind" db:"kind"`
	ContentID  string    `json:"content_id" db:"content_id"`
	Title      string    `json:"title" db:"title"`
	Text       string    `json:"text" db:"text"`
	OccurredAt time.Time `json:"occurred_at" db:"occurred_at"`
	RoundID    *int64    `json:"round_id,omitempty" db:"round_id"`
	OutcomeID  string    `json:"outcome_id,omitempty" db:"outcome_id"`
	OnShelf    bool      `json:"on_shelf" db:"on_shelf"`
}

type PetAlbumPage struct {
	Entries    []PetAlbumEntry `json:"entries"`
	NextBefore int64           `json:"next_before,omitempty"`
}
