package domain

import (
	"context"
	"strconv"
)

const PetStoryReadyPushType = "pet_story_ready"

type PetStoryPushKey struct {
	RoundID     int64 `db:"round_id"`
	RecipientID int64 `db:"recipient_id"`
}

func (k PetStoryPushKey) EventID() string {
	return PetStoryReadyPushType + ":" + strconv.FormatInt(k.RoundID, 10) + ":" + strconv.FormatInt(k.RecipientID, 10)
}

type PetStoryPush struct {
	PetStoryPushKey
	PetID        int64
	AlbumEntryID int64
}

type PetStoryPushSender interface {
	SendPetStoryReady(ctx context.Context, token string, push PetStoryPush) error
}
