package usecases

import (
	"bytes"
	"encoding/binary"
	"image"
	"image/color"
	"image/jpeg"
	"testing"
)

func TestNormalizeAvatarAppliesJPEGOrientationAndDiscardsEXIF(t *testing.T) {
	source := image.NewGray(image.Rect(0, 0, 32, 32))
	for y := range 32 {
		for x := 16; x < 32; x++ {
			source.SetGray(x, y, color.Gray{Y: 255})
		}
	}
	var jpegInput bytes.Buffer
	if err := jpeg.Encode(&jpegInput, source, nil); err != nil {
		t.Fatal(err)
	}
	exif := []byte{
		'E', 'x', 'i', 'f', 0, 0,
		'I', 'I', 42, 0, 8, 0, 0, 0, // TIFF header and position of the first directory.
		1, 0, // One entry.
		0x12, 1, 3, 0, 1, 0, 0, 0, 6, 0, 0, 0, // Short orientation value 6.
		0, 0, 0, 0,
	}
	original := jpegInput.Bytes()
	withOrientation := append([]byte{0xff, 0xd8, 0xff, 0xe1}, binary.BigEndian.AppendUint16(nil, uint16(len(exif)+2))...)
	withOrientation = append(withOrientation, exif...)
	withOrientation = append(withOrientation, original[2:]...)
	normalized, err := normalizeAvatar("image/jpeg", withOrientation)
	if err != nil {
		t.Fatal(err)
	}
	if bytes.Contains(normalized, []byte("Exif")) {
		t.Fatal("normalized image contains EXIF")
	}
	rotated, err := jpeg.Decode(bytes.NewReader(normalized))
	if err != nil {
		t.Fatal(err)
	}
	top := color.GrayModel.Convert(rotated.At(24, 7)).(color.Gray).Y
	bottom := color.GrayModel.Convert(rotated.At(7, 24)).(color.Gray).Y
	if top > 10 || bottom < 245 {
		t.Fatalf("JPEG orientation did not rotate the dark and light halves: top=%d bottom=%d", top, bottom)
	}
}
