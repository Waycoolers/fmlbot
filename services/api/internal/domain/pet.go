package domain

import (
	"context"
	"errors"
	"slices"
	"time"
)

var (
	ErrPetChanged           = errors.New("pet changed")
	ErrPetNotHatched        = errors.New("pet has not hatched")
	ErrPetCareDayChanged    = errors.New("care day changed")
	ErrPetInsufficientStars = errors.New("insufficient stars")
	ErrPetInvalidName       = errors.New("invalid pet name")
	ErrPetBedRequired       = errors.New("pet bed is required")
)

const (
	PetCareActionReward = 5
	PetCareBonus        = 10
	PetCareDailyMax     = 6*PetCareActionReward + PetCareBonus
	PetNameMaxLength    = 40
)

type PetPair struct {
	PartnerID int64 `json:"partner_id"`
	Version   int64 `json:"version"`
}

type PetState struct {
	Status        PetStatus         `json:"status"`
	Pair          *PetPair          `json:"pair,omitempty"`
	Pet           *Pet              `json:"pet,omitempty"`
	Players       *PetPlayers       `json:"players,omitempty"`
	CareResult    *PetCareResult    `json:"care_result,omitempty"`
	MissionResult *PetMissionResult `json:"mission_result,omitempty"`
	Round         *PetRoundView     `json:"round,omitempty"`
	RoundResult   *PetRoundReceipt  `json:"round_result,omitempty"`
}

type PetPlayers struct {
	Me      PetPlayer `json:"me"`
	Partner PetPlayer `json:"partner"`
}

type PetPlayer struct {
	ID       int64  `json:"user_id"`
	Username string `json:"username"`
	Avatar   Avatar `json:"avatar"`
}

type PetStatus string

const (
	PetUnpaired PetStatus = "unpaired"
	PetEmpty    PetStatus = "empty"
	PetEgg      PetStatus = "egg"
	PetHatched  PetStatus = "hatched"
)

type Pet struct {
	ID      int64        `json:"id"`
	Egg     PetEggStatus `json:"egg"`
	Balance int64        `json:"balance"`
	Hatch   *PetHatch    `json:"hatch,omitempty"`
	Care    *PetCare     `json:"care,omitempty"`
	Mission *PetMission  `json:"mission,omitempty"`
	Home    *PetHome     `json:"home,omitempty"`
	Shop    []PetItem    `json:"shop,omitempty"`
}

type PetEggStatus struct {
	Progress        int  `json:"progress"`
	Required        int  `json:"required"`
	WarmedByMe      bool `json:"warmed_by_me"`
	WarmedByPartner bool `json:"warmed_by_partner"`
}

type PetHatch struct {
	Species    string  `json:"species"`
	Appearance string  `json:"appearance"`
	Name       *string `json:"name"`
	Seen       bool    `json:"seen"`
}

type PetCare struct {
	Day            string          `json:"day"`
	ResetsAt       time.Time       `json:"resets_at"`
	MyActions      []PetCareAction `json:"my_actions"`
	PartnerActions []PetCareAction `json:"partner_actions"`
	ActionReward   int             `json:"action_reward"`
	BonusReward    int             `json:"bonus_reward"`
	BonusAwarded   bool            `json:"bonus_awarded"`
	StarsEarned    int             `json:"stars_earned"`
	DailyMax       int             `json:"daily_max"`
}

type PetCareAction string

const (
	PetFeed   PetCareAction = "feed"
	PetPlay   PetCareAction = "play"
	PetStroke PetCareAction = "stroke"
)

type PetCareResult struct {
	Action            PetCareAction `json:"action"`
	StarsAwarded      int           `json:"stars_awarded"`
	BonusStarsAwarded int           `json:"bonus_stars_awarded"`
}

type PetItem struct {
	ID        string `json:"id"`
	Price     int64  `json:"price"`
	Purchased bool   `json:"purchased"`
	CanBuy    bool   `json:"can_buy"`
}

var petCatalog = [...]PetItem{
	{ID: "ball", Price: 120},
	{ID: "bed", Price: 200},
	{ID: "star_lamp", Price: 320},
}

func PetItemPrice(id string) int64 {
	for _, item := range petCatalog {
		if item.ID == id {
			return item.Price
		}
	}
	return 0
}

func PetShop(balance int64, purchases []string) []PetItem {
	items := slices.Clone(petCatalog[:])
	for i := range items {
		items[i].Purchased = slices.Contains(purchases, items[i].ID)
		items[i].CanBuy = !items[i].Purchased && balance >= items[i].Price
	}
	return items
}

type PetOperation string

const (
	PetCreate      PetOperation = "create"
	PetWarm        PetOperation = "warm"
	PetSeeHatch    PetOperation = "see_hatch"
	PetRecordCare  PetOperation = "care"
	PetPlayMission PetOperation = "play_mission"
	PetPurchase    PetOperation = "purchase"
	PetRename      PetOperation = "rename"
	PetStrokeToday PetOperation = "stroke_today"
	PetRest        PetOperation = "rest"
	PetFavorite    PetOperation = "favorite"
	PetStartRound  PetOperation = "start_round"
	PetPlayRound   PetOperation = "play_round"
	PetRetryStory  PetOperation = "retry_story"
	PetSetShelf    PetOperation = "set_shelf"
)

type PetUpdate struct {
	Operation      PetOperation
	Modern         bool
	Pair           PetPair
	PetID          int64
	Action         PetCareAction
	Day            string
	Turn           int
	Answer         *PetMissionAnswer
	VariantID      string
	ItemID         string
	Name           string
	ActivityID     string
	Kind           string
	ContentID      string
	ContentVersion int
	RoundID        int64
	Answers        []PetRoundAnswer
	EntryID        int64
	OnShelf        *bool
}

type PetsRepo interface {
	GetPet(ctx context.Context, userID int64, modern bool) (PetState, error)
	UpdatePet(ctx context.Context, userID int64, update PetUpdate) (PetState, error)
	GetPetRound(ctx context.Context, userID, petID, roundID int64) (PetRoundView, error)
	GetPetAlbum(ctx context.Context, userID, petID, before int64) (PetAlbumPage, error)
	ClaimPetStory(ctx context.Context, now time.Time) (PetStoryJob, bool, error)
	FinishPetStory(ctx context.Context, job PetStoryJob, result *PetStoryText, now time.Time) error
	DuePetStoryPushes(ctx context.Context, now time.Time) ([]PetStoryPushKey, error)
	DeliverPetStoryPush(ctx context.Context, key PetStoryPushKey, now time.Time, send func(context.Context, string, PetStoryPush) error) error
}
