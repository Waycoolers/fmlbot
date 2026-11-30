package domain

import (
	"errors"
	"fmt"
	"slices"
)

var (
	ErrAvatarInvalidPreset     = errors.New("unknown avatar preset")
	ErrAvatarInvalidImage      = errors.New("invalid avatar image")
	ErrAvatarTooLarge          = errors.New("avatar upload exceeds 5 MiB")
	ErrAvatarUnsupportedFormat = errors.New("unsupported avatar image format")
	ErrAvatarInvalidDimensions = errors.New("avatar image exceeds 4096 pixels on one side")
	ErrAvatarNotFound          = errors.New("avatar not found")
)

const AvatarUploadMaxBytes = 5 << 20

var avatarPresets = [...]string{"fox", "owl", "cat", "bear", "rabbit", "raccoon"}

func IsAvatarPreset(id string) bool { return slices.Contains(avatarPresets[:], id) }

type Avatar struct {
	Kind     string `json:"kind"`
	PresetID string `json:"preset_id,omitempty"`
	URL      string `json:"url,omitempty"`
}

func ProfileAvatar(userID int64, presetID, version *string) Avatar {
	switch {
	case presetID != nil:
		return Avatar{Kind: "preset", PresetID: *presetID}
	case version != nil:
		return Avatar{Kind: "upload", URL: fmt.Sprintf("/users/%d/avatar/%s", userID, *version)}
	default:
		return Avatar{Kind: "initials"}
	}
}

type AvatarUpdate struct {
	PresetID *string
	Version  *string
	JPEG     []byte
}
