package domain

import (
	"bytes"
	"embed"
	"encoding/json"
	"fmt"
	"io/fs"
	"regexp"

	"github.com/Waycoolers/fmlbot/pkg/plans"
)

type PetCatalog struct {
	Version    int                `json:"version"`
	Stories    []PetStoryTemplate `json:"stories"`
	Decks      []PetDeck          `json:"decks"`
	Evening    PetEvening         `json:"evening"`
	Walk       PetJourney         `json:"walk"`
	Lighthouse PetJourney         `json:"lighthouse"`
}

type PetStoryTemplate struct {
	ID      string      `json:"id"`
	Title   string      `json:"title"`
	Premise string      `json:"premise"`
	Blocks  [][]PetCard `json:"blocks"`
}

type PetDeck struct {
	ID        string    `json:"id"`
	Title     string    `json:"title"`
	MinAge    PetAge    `json:"min_age"`
	AdultOnly bool      `json:"adult_only"`
	Cards     []PetCard `json:"cards"`
}

type PetEvening struct {
	ID     string                `json:"id"`
	Title  string                `json:"title"`
	Blocks [][]PetCard           `json:"blocks"`
	Ideas  map[string]plans.Card `json:"ideas"`
}

type PetJourney struct {
	ID       string                `json:"id"`
	Title    string                `json:"title"`
	Chapters []PetChapter          `json:"chapters"`
	Endings  map[string]PetOutcome `json:"endings"`
	Extra    *PetSouvenir          `json:"extra,omitempty"`
}

type PetChapter struct {
	ID     string             `json:"id"`
	Title  string             `json:"title"`
	Scene  string             `json:"scene"`
	First  PetCard            `json:"first"`
	Second map[string]PetCard `json:"second"`
	Arrive map[string]string  `json:"arrive,omitempty"`
}

type PetSouvenir struct {
	ID    string `json:"id"`
	Title string `json:"title"`
	Text  string `json:"text"`
}

// PetRoundSpec is persisted at start. New catalog versions only affect new rounds.
type PetRoundSpec struct {
	Title           string                `json:"title"`
	Mode            string                `json:"mode,omitempty"`
	Premise         string                `json:"premise,omitempty"`
	Blocks          [][]PetCard           `json:"blocks,omitempty"`
	Chapters        []PetChapter          `json:"chapters,omitempty"`
	Ideas           map[string]plans.Card `json:"ideas,omitempty"`
	Endings         map[string]PetOutcome `json:"endings,omitempty"`
	Extra           *PetSouvenir          `json:"extra,omitempty"`
	ActivityID      string                `json:"activity_id"`
	TurnStars       int                   `json:"turn_stars"`
	CompletionStars int                   `json:"completion_stars"`
	MatchSouvenir   *PetSouvenir          `json:"match_souvenir,omitempty"`
}

func (s PetRoundSpec) Turns() int {
	if len(s.Chapters) > 0 {
		return len(s.Chapters) * 2
	}
	return len(s.Blocks)
}

func (s PetRoundSpec) Cards(turn int, choices []string) []PetCard {
	if len(s.Chapters) == 0 {
		return s.Blocks[turn-1]
	}
	chapter := s.Chapters[(turn-1)/2]
	if turn%2 == 1 {
		return []PetCard{chapter.First}
	}
	return []PetCard{chapter.Second[choices[turn-2]]}
}

func (j PetJourney) Spec(activityID string) PetRoundSpec {
	return PetRoundSpec{
		Title: j.Title, Chapters: j.Chapters, Endings: j.Endings,
		Extra: j.Extra, ActivityID: activityID,
	}
}

//go:embed pet_content/*.json
var petCatalogFiles embed.FS

var PetContent = loadPetCatalog()

func loadPetCatalog() PetCatalog {
	files, err := fs.Glob(petCatalogFiles, "pet_content/catalog.v*.json")
	if err != nil {
		panic(err)
	}
	var latest PetCatalog
	versions := make(map[int]bool, len(files))
	for _, file := range files {
		data, err := petCatalogFiles.ReadFile(file)
		if err != nil {
			panic(err)
		}
		decoder := json.NewDecoder(bytes.NewReader(data))
		decoder.DisallowUnknownFields()
		var catalog PetCatalog
		if err := decoder.Decode(&catalog); err != nil {
			panic(fmt.Errorf("pet catalog %s: %w", file, err))
		}
		if err := catalog.Validate(); err != nil {
			panic(fmt.Errorf("pet catalog %s: %w", file, err))
		}
		if versions[catalog.Version] {
			panic(fmt.Errorf("duplicate pet catalog version %d", catalog.Version))
		}
		versions[catalog.Version] = true
		if catalog.Version > latest.Version {
			latest = catalog
		}
	}
	if latest.Version == 0 {
		panic("no pet catalogs")
	}
	return latest
}

var petContentID = regexp.MustCompile(`^[a-z][a-z0-9_]{0,63}$`)

func (c PetCatalog) Validate() error {
	if c.Version < 1 || len(c.Stories) == 0 || len(c.Decks) == 0 {
		return fmt.Errorf("version, stories and decks required")
	}
	ids := make(map[string]bool)
	for _, story := range c.Stories {
		if !petContentID.MatchString(story.ID) || ids[story.ID] || !validPetText(story.Title, 80) ||
			!validPetText(story.Premise, 600) || !validPetBlocks(story.Blocks, 3) {
			return fmt.Errorf("invalid pet story %q", story.ID)
		}
		for _, block := range story.Blocks {
			for _, card := range block {
				for _, option := range card.Options {
					if !validPetText(option.Label, 160) {
						return fmt.Errorf("story %q option %q exceeds answer limit", story.ID, option.ID)
					}
				}
			}
		}
		ids[story.ID] = true
	}
	hasBabyDeck := false
	for _, deck := range c.Decks {
		if !petContentID.MatchString(deck.ID) || ids[deck.ID] || !validPetText(deck.Title, 80) ||
			!PetAdult.Allows(deck.MinAge) || (deck.AdultOnly && deck.MinAge != PetAdult) ||
			len(deck.Cards) < 5 || !validPetCards(deck.Cards) {
			return fmt.Errorf("invalid pet deck %q", deck.ID)
		}
		hasBabyDeck = hasBabyDeck || deck.MinAge == PetBaby
		ids[deck.ID] = true
	}
	if !hasBabyDeck {
		return fmt.Errorf("pet catalog needs a baby deck")
	}
	if !petContentID.MatchString(c.Evening.ID) || ids[c.Evening.ID] || !validPetText(c.Evening.Title, 80) || !validPetBlocks(c.Evening.Blocks, 1) {
		return fmt.Errorf("invalid evening cards")
	}
	for _, mood := range c.Evening.Blocks[0][0].Options {
		for _, format := range c.Evening.Blocks[1][0].Options {
			if !c.Evening.Ideas[mood.ID+"|"+format.ID].Valid() {
				return fmt.Errorf("invalid evening idea for %s/%s", mood.ID, format.ID)
			}
		}
	}
	if err := c.Walk.validate(1); err != nil {
		return err
	}
	if c.Walk.Extra == nil || c.Walk.Extra.ID != "map_fragment" || !validPetText(c.Walk.Extra.Title, 80) || !validPetText(c.Walk.Extra.Text, 600) {
		return fmt.Errorf("walk needs a map fragment")
	}
	return c.Lighthouse.validate(3)
}

func validPetBlocks(blocks [][]PetCard, count int) bool {
	return len(blocks) == 2 && len(blocks[0]) == count && len(blocks[1]) == count &&
		validPetCards(append(append([]PetCard{}, blocks[0]...), blocks[1]...))
}

func validPetCards(cards []PetCard) bool {
	cardIDs := make(map[string]bool, len(cards))
	for _, card := range cards {
		if !petContentID.MatchString(card.ID) || cardIDs[card.ID] || !validPetText(card.Text, 300) || len(card.Options) < 2 {
			return false
		}
		optionIDs := make(map[string]bool, len(card.Options))
		for _, option := range card.Options {
			if !petContentID.MatchString(option.ID) || optionIDs[option.ID] || !validPetText(option.Label, 180) {
				return false
			}
			optionIDs[option.ID] = true
		}
		cardIDs[card.ID] = true
	}
	return true
}

func (j PetJourney) validate(chapters int) error {
	if !petContentID.MatchString(j.ID) || !validPetText(j.Title, 80) || len(j.Chapters) != chapters {
		return fmt.Errorf("invalid pet journey %q", j.ID)
	}
	chapterIDs := make(map[string]bool, chapters)
	for _, chapter := range j.Chapters {
		if !petContentID.MatchString(chapter.ID) || chapterIDs[chapter.ID] || !validPetText(chapter.Title, 80) ||
			!validPetText(chapter.Scene, 600) || !validPetCards([]PetCard{chapter.First}) {
			return fmt.Errorf("invalid chapter %q", chapter.ID)
		}
		chapterIDs[chapter.ID] = true
		for _, option := range chapter.First.Options {
			if !validPetCards([]PetCard{chapter.Second[option.ID]}) {
				return fmt.Errorf("missing or invalid transition %s/%s", chapter.ID, option.ID)
			}
		}
	}
	firstEndingChoice := j.Chapters[0].First
	if chapters == 3 {
		firstEndingChoice = j.Chapters[1].First
	}
	last := j.Chapters[chapters-1]
	keys := make(map[string]bool)
	for _, first := range firstEndingChoice.Options {
		for _, path := range last.First.Options {
			if chapters == 1 && path.ID != first.ID {
				continue
			}
			for _, second := range last.Second[path.ID].Options {
				keys[first.ID+"|"+second.ID] = true
			}
		}
	}
	outcomes := make(map[string]bool)
	for key := range keys {
		o := j.Endings[key]
		if !petContentID.MatchString(o.ID) || outcomes[o.ID] || !validPetText(o.Title, 80) ||
			!validPetText(o.Text, 600) || !petContentID.MatchString(o.SouvenirID) || !validPetText(o.SouvenirTitle, 80) {
			return fmt.Errorf("invalid pet ending %s/%s", j.ID, key)
		}
		outcomes[o.ID] = true
	}
	if len(j.Endings) != len(keys) {
		return fmt.Errorf("unreachable ending in %s", j.ID)
	}
	return nil
}
