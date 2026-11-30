package domain

import (
	"bytes"
	"encoding/json"
	"fmt"
	"io"
	"io/fs"
	"slices"
	"strconv"
	"strings"
)

type PetDinnerCompose struct {
	Bases         []PetIngredient        `json:"bases,omitempty"`
	Ingredients   []PetIngredient        `json:"ingredients,omitempty"`
	PlateOptions  []PetDinnerPlateChoice `json:"plate_options,omitempty"`
	Plate         *PetDinnerPlate        `json:"plate,omitempty"`
	Methods       []PetIngredient        `json:"methods,omitempty"`
	Additions     []PetIngredient        `json:"additions,omitempty"`
	FinishOptions []PetDinnerFinish      `json:"finish_options,omitempty"`
	Wish          *PetDinnerWish         `json:"wish,omitempty"`
	Result        *PetDinnerDish         `json:"result,omitempty"`
}

type PetDinnerPlateChoice struct {
	BaseID        string   `json:"base_id"`
	IngredientIDs []string `json:"ingredient_ids"`
}

type PetDinnerPlate struct {
	Base        PetIngredient   `json:"base"`
	Ingredients []PetIngredient `json:"ingredients"`
}

type PetDinnerFinish struct {
	MethodID   string `json:"method_id"`
	AdditionID string `json:"addition_id"`
}

type PetDinnerWish struct {
	ID   string `json:"id"`
	Text string `json:"text"`
}

type PetDinnerDish struct {
	ID           string `json:"id"`
	Title        string `json:"title"`
	Presentation string `json:"presentation"`
	Reaction     string `json:"reaction"`
	WishMet      *bool  `json:"wish_met,omitempty"`
}

type petComposeDinner struct {
	ID          string             `json:"id"`
	Bases       []PetIngredient    `json:"bases"`
	Ingredients []PetIngredient    `json:"ingredients"`
	Methods     []PetIngredient    `json:"methods"`
	Additions   []PetIngredient    `json:"additions"`
	Wish        *PetDinnerWish     `json:"wish,omitempty"`
	Plates      []petComposePlate  `json:"plates"`
	Finishes    []petComposeFinish `json:"finishes"`
}

type petComposePlate struct {
	PetDinnerPlateChoice
	FinishIDs []string `json:"finish_ids"`
}

type petComposeFinish struct {
	PetDinnerFinish
	ID           string   `json:"id"`
	Title        string   `json:"title"`
	Presentation string   `json:"presentation"`
	Reaction     string   `json:"reaction"`
	Traits       []string `json:"traits,omitempty"`
	WishReaction string   `json:"wish_reaction,omitempty"`
}

type petComposeCatalog struct {
	Version int                `json:"version"`
	Dinners []petComposeDinner `json:"dinners"`
}

type petComposeDirectory struct {
	active []PetMissionDefinition
	byID   map[string]PetMissionDefinition
}

var petComposeDinners = loadPetComposeDinners()

func loadPetComposeDinners() petComposeDirectory {
	files, err := fs.Glob(petCatalogFiles, "pet_content/dinners.v*.json")
	if err != nil {
		panic(err)
	}
	directory := petComposeDirectory{byID: make(map[string]PetMissionDefinition)}
	var latest int
	for _, file := range files {
		data, err := petCatalogFiles.ReadFile(file)
		if err != nil {
			panic(err)
		}
		decoder := json.NewDecoder(bytes.NewReader(data))
		decoder.DisallowUnknownFields()
		var catalog petComposeCatalog
		if err := decoder.Decode(&catalog); err != nil {
			panic(fmt.Errorf("pet dinners %s: %w", file, err))
		}
		if decoder.Decode(new(any)) != io.EOF || catalog.Version < 2 || len(catalog.Dinners) == 0 ||
			file != fmt.Sprintf("pet_content/dinners.v%d.json", catalog.Version) {
			panic(fmt.Errorf("invalid pet dinner catalog %s", file))
		}
		definitions := make([]PetMissionDefinition, 0, len(catalog.Dinners))
		for i := range catalog.Dinners {
			dinner := &catalog.Dinners[i]
			if _, exists := directory.byID[dinner.ID]; exists {
				panic(fmt.Errorf("duplicate pet dinner ID %q", dinner.ID))
			}
			if err := dinner.validate(catalog.Version); err != nil {
				panic(fmt.Errorf("pet dinner %q: %w", dinner.ID, err))
			}
			definition := PetMissionDefinition{
				Type: PetMissionDinner, VariantID: dinner.ID, ContentVersion: catalog.Version, compose: dinner,
			}
			definitions = append(definitions, definition)
			directory.byID[dinner.ID] = definition
		}
		if catalog.Version > latest {
			latest, directory.active = catalog.Version, definitions
		}
	}
	if latest == 0 {
		panic("no pet dinner catalogs")
	}
	return directory
}

func (d *petComposeDinner) validate(version int) error {
	if !petContentID.MatchString(d.ID) || !strings.HasSuffix(d.ID, "_v"+strconv.Itoa(version)) || len(d.Plates) == 0 {
		return fmt.Errorf("versioned ID and plates required")
	}
	for _, cards := range [][]PetIngredient{d.Bases, d.Ingredients, d.Methods, d.Additions} {
		ids := make(map[string]bool)
		for _, card := range cards {
			if !petContentID.MatchString(card.ID) || ids[card.ID] || !validPetText(card.Title, 80) {
				return fmt.Errorf("invalid or duplicate card %q", card.ID)
			}
			ids[card.ID] = true
		}
	}
	if d.Wish != nil && (!petContentID.MatchString(d.Wish.ID) || !validPetText(d.Wish.Text, 160)) {
		return fmt.Errorf("invalid wish")
	}
	finishes := make(map[string]petComposeFinish)
	for _, finish := range d.Finishes {
		if !petContentID.MatchString(finish.ID) || finishes[finish.ID].ID != "" ||
			dinnerCard(d.Methods, finish.MethodID).ID == "" || dinnerCard(d.Additions, finish.AdditionID).ID == "" ||
			!validPetText(finish.Title, 80) || !validPetText(finish.Presentation, 300) || !validPetText(finish.Reaction, 300) {
			return fmt.Errorf("invalid or duplicate finish %q", finish.ID)
		}
		if d.Wish != nil && slices.Contains(finish.Traits, d.Wish.ID) && !validPetText(finish.WishReaction, 300) {
			return fmt.Errorf("missing wish reaction for finish %q", finish.ID)
		}
		finishes[finish.ID] = finish
	}
	seen := make(map[[3]string]bool)
	for _, plate := range d.Plates {
		ids := plate.IngredientIDs
		if dinnerCard(d.Bases, plate.BaseID).ID == "" || len(ids) != 2 || ids[0] == ids[1] ||
			dinnerCard(d.Ingredients, ids[0]).ID == "" || dinnerCard(d.Ingredients, ids[1]).ID == "" {
			return fmt.Errorf("invalid plate for %q", plate.BaseID)
		}
		key := [3]string{plate.BaseID, min(ids[0], ids[1]), max(ids[0], ids[1])}
		if seen[key] || len(plate.FinishIDs) < 2 {
			return fmt.Errorf("duplicate plate or fewer than two finishes for %v", key)
		}
		seen[key] = true
		pairs := make(map[PetDinnerFinish]bool)
		wishMatches := 0
		for _, id := range plate.FinishIDs {
			finish, exists := finishes[id]
			if !exists || pairs[finish.PetDinnerFinish] {
				return fmt.Errorf("unknown or ambiguous finish %q for %v", id, key)
			}
			pairs[finish.PetDinnerFinish] = true
			if d.Wish != nil && slices.Contains(finish.Traits, d.Wish.ID) {
				wishMatches++
			}
		}
		if d.Wish != nil && wishMatches < 2 {
			return fmt.Errorf("wish for %v must have at least two matching finishes", key)
		}
	}
	return nil
}

func dinnerCard(cards []PetIngredient, id string) PetIngredient {
	for _, card := range cards {
		if card.ID == id {
			return card
		}
	}
	return PetIngredient{}
}

func (d *petComposeDinner) plate(answer PetMissionAnswer) *petComposePlate {
	for i, plate := range d.Plates {
		if plate.BaseID == answer.BaseID && samePetDinnerIngredients(plate.IngredientIDs, answer.BaseIngredientIDs) {
			return &d.Plates[i]
		}
	}
	return nil
}

func (d *petComposeDinner) accepts(turn int, answer PetMissionAnswer, first *PetMissionAnswer) bool {
	if answer.RecipeID != "" || answer.ToppingIngredientID != "" || len(answer.Notes) != 0 {
		return false
	}
	if turn == 1 {
		return answer.MethodID == "" && answer.AdditionID == "" && d.plate(answer) != nil
	}
	return turn == 2 && first != nil && answer.BaseID == "" && len(answer.BaseIngredientIDs) == 0 &&
		d.finish(*first, answer) != nil
}

func (d *petComposeDinner) finish(first, second PetMissionAnswer) *petComposeFinish {
	plate := d.plate(first)
	if plate == nil {
		return nil
	}
	for i, finish := range d.Finishes {
		if finish.MethodID == second.MethodID && finish.AdditionID == second.AdditionID && slices.Contains(plate.FinishIDs, finish.ID) {
			return &d.Finishes[i]
		}
	}
	return nil
}

func (d PetMissionDefinition) ResolveDinner(first, second PetMissionAnswer) *PetDinnerDish {
	finish := d.compose.finish(first, second)
	if finish == nil {
		return nil
	}
	dish := &PetDinnerDish{ID: finish.ID, Title: finish.Title, Presentation: finish.Presentation, Reaction: finish.Reaction}
	if wish := d.compose.Wish; wish != nil {
		met := slices.Contains(finish.Traits, wish.ID)
		dish.WishMet = &met
		if met {
			dish.Reaction = finish.WishReaction
		}
	}
	return dish
}

func (d PetMissionDefinition) ComposeDinnerDisplay(first *PetMissionAnswer, result *PetDinnerDish) *PetDinner {
	dinner := d.compose
	view := &PetDinnerCompose{Wish: dinner.Wish, Result: result}
	if first == nil {
		view.Bases, view.Ingredients = dinner.Bases, dinner.Ingredients
		for _, plate := range dinner.Plates {
			view.PlateOptions = append(view.PlateOptions, plate.PetDinnerPlateChoice)
		}
		return &PetDinner{Compose: view}
	}
	plate := dinner.plate(*first)
	if plate == nil {
		return &PetDinner{Compose: view}
	}
	view.Plate = &PetDinnerPlate{
		Base: dinnerCard(dinner.Bases, plate.BaseID),
		Ingredients: []PetIngredient{
			dinnerCard(dinner.Ingredients, plate.IngredientIDs[0]),
			dinnerCard(dinner.Ingredients, plate.IngredientIDs[1]),
		},
	}
	for _, finish := range dinner.Finishes {
		if slices.Contains(plate.FinishIDs, finish.ID) {
			view.FinishOptions = append(view.FinishOptions, finish.PetDinnerFinish)
		}
	}
	for _, method := range dinner.Methods {
		if slices.ContainsFunc(view.FinishOptions, func(f PetDinnerFinish) bool { return f.MethodID == method.ID }) {
			view.Methods = append(view.Methods, method)
		}
	}
	for _, addition := range dinner.Additions {
		if slices.ContainsFunc(view.FinishOptions, func(f PetDinnerFinish) bool { return f.AdditionID == addition.ID }) {
			view.Additions = append(view.Additions, addition)
		}
	}
	return &PetDinner{Compose: view}
}
