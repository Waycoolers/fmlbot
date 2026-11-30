package usecases

import (
	"bytes"
	"context"
	"crypto/sha256"
	"encoding/binary"
	"encoding/hex"
	"image"
	"image/color"
	"image/draw"
	"image/jpeg"
	_ "image/png"
	"net/http"

	"github.com/Waycoolers/fmlbot/pkg/errs"
	"github.com/Waycoolers/fmlbot/services/api/internal/domain"
	xdraw "golang.org/x/image/draw"
	_ "golang.org/x/image/webp"
)

func (uc *UseCase) ChooseAvatar(ctx context.Context, userID int64, kind, presetID string) (*domain.UserResponse, error) {
	var update domain.AvatarUpdate
	switch kind {
	case "initials":
		if presetID != "" {
			return nil, errs.ErrBadRequest
		}
	case "preset":
		if !domain.IsAvatarPreset(presetID) {
			return nil, domain.ErrAvatarInvalidPreset
		}
		update.PresetID = &presetID
	default:
		return nil, errs.ErrBadRequest
	}
	return uc.users.UpdateAvatar(ctx, userID, update)
}

func (uc *UseCase) UploadAvatar(ctx context.Context, userID int64, mediaType string, data []byte) (*domain.UserResponse, error) {
	encoded, err := normalizeAvatar(mediaType, data)
	if err != nil {
		return nil, err
	}
	digest := sha256.Sum256(encoded)
	version := hex.EncodeToString(digest[:])
	return uc.users.UpdateAvatar(ctx, userID, domain.AvatarUpdate{Version: &version, JPEG: encoded})
}

func (uc *UseCase) GetAvatarImage(ctx context.Context, viewerID, ownerID int64, version string) ([]byte, error) {
	if len(version) != 2*sha256.Size || ownerID <= 0 {
		return nil, domain.ErrAvatarNotFound
	}
	decoded, err := hex.DecodeString(version)
	if err != nil || version != hex.EncodeToString(decoded) {
		return nil, domain.ErrAvatarNotFound
	}
	return uc.users.GetAvatarImage(ctx, viewerID, ownerID, version)
}

func normalizeAvatar(mediaType string, data []byte) ([]byte, error) {
	switch mediaType {
	case "image/jpeg", "image/png", "image/webp":
	default:
		return nil, domain.ErrAvatarUnsupportedFormat
	}
	if len(data) > domain.AvatarUploadMaxBytes {
		return nil, domain.ErrAvatarTooLarge
	}
	if http.DetectContentType(data) != mediaType {
		return nil, domain.ErrAvatarInvalidImage
	}
	config, _, err := image.DecodeConfig(bytes.NewReader(data))
	if err != nil || config.Width < 1 || config.Height < 1 {
		return nil, domain.ErrAvatarInvalidImage
	}
	if config.Width > 4096 || config.Height > 4096 {
		return nil, domain.ErrAvatarInvalidDimensions
	}
	source, _, err := image.Decode(bytes.NewReader(data))
	if err != nil || source.Bounds().Size() != image.Pt(config.Width, config.Height) {
		return nil, domain.ErrAvatarInvalidImage
	}

	cropSize := min(config.Width, config.Height)
	size := min(cropSize, 256)
	origin := source.Bounds().Min.Add(image.Pt((config.Width-cropSize)/2, (config.Height-cropSize)/2))
	crop := image.Rectangle{Min: origin, Max: origin.Add(image.Pt(cropSize, cropSize))}
	square := image.NewRGBA(image.Rect(0, 0, size, size))
	draw.Draw(square, square.Bounds(), image.NewUniform(color.White), image.Point{}, draw.Src)
	xdraw.CatmullRom.Scale(square, square.Bounds(), source, crop, draw.Over, nil)
	if mediaType == "image/jpeg" {
		square = orientAvatar(square, jpegOrientation(data))
	}

	var output bytes.Buffer
	if err := jpeg.Encode(&output, square, &jpeg.Options{Quality: 82}); err != nil {
		return nil, err
	}
	return output.Bytes(), nil
}

// Read just the orientation tag so the re-encoded JPEG can discard the original metadata.
func jpegOrientation(data []byte) uint16 {
	for data = data[2:]; len(data) >= 4 && data[0] == 0xff; {
		if data[1] == 0xff {
			data = data[1:]
			continue
		}
		if data[1] == 0xda || data[1] == 0xd9 {
			break
		}
		length := int(binary.BigEndian.Uint16(data[2:4]))
		if length < 2 || length > len(data)-2 {
			break
		}
		segment := data[4 : 2+length]
		if data[1] == 0xe1 && bytes.HasPrefix(segment, []byte("Exif\x00\x00")) {
			return exifOrientation(segment[6:])
		}
		data = data[2+length:]
	}
	return 1
}

func exifOrientation(data []byte) uint16 {
	if len(data) < 8 {
		return 1
	}
	var order binary.ByteOrder
	switch string(data[:2]) {
	case "II":
		order = binary.LittleEndian
	case "MM":
		order = binary.BigEndian
	default:
		return 1
	}
	offset := order.Uint32(data[4:8])
	if order.Uint16(data[2:4]) != 42 || offset < 8 || offset > uint32(len(data)-2) {
		return 1
	}
	entries := int(order.Uint16(data[offset:]))
	data = data[offset+2:]
	for i := 0; i < entries && len(data) >= 12; i++ {
		if order.Uint16(data) == 0x0112 && order.Uint16(data[2:]) == 3 && order.Uint32(data[4:]) == 1 {
			return order.Uint16(data[8:])
		}
		data = data[12:]
	}
	return 1
}

func orientAvatar(source *image.RGBA, orientation uint16) *image.RGBA {
	if orientation < 2 || orientation > 8 {
		return source
	}
	last := source.Bounds().Dx() - 1
	target := image.NewRGBA(source.Bounds())
	for y := 0; y <= last; y++ {
		for x := 0; x <= last; x++ {
			sx, sy := x, y
			switch orientation {
			case 2:
				sx = last - x
			case 3:
				sx, sy = last-x, last-y
			case 4:
				sy = last - y
			case 5:
				sx, sy = y, x
			case 6:
				sx, sy = y, last-x
			case 7:
				sx, sy = last-y, last-x
			case 8:
				sx, sy = last-y, x
			}
			target.SetRGBA(x, y, source.RGBAAt(sx, sy))
		}
	}
	return target
}
