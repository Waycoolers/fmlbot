package domain

import (
	"testing"
	"time"
)

func TestPetDinnerHasOneSolutionPerHint(t *testing.T) {
	for i := range petDinnerVariants {
		variant := &petDinnerVariants[i]
		for _, recipe := range variant.recipes {
			var baseSolutions, toppingSolutions int
			for j, first := range variant.baseCards {
				for _, second := range variant.baseCards[j+1:] {
					if variant.accepts(1, PetMissionAnswer{RecipeID: recipe.ID, BaseIngredientIDs: []string{first.ID, second.ID}}, nil) {
						baseSolutions++
					}
				}
			}
			opening := PetMissionAnswer{RecipeID: recipe.ID, BaseIngredientIDs: recipe.base[:]}
			for _, topping := range variant.toppingCards {
				if variant.accepts(2, PetMissionAnswer{ToppingIngredientID: topping.ID}, &opening) {
					toppingSolutions++
				}
			}
			if baseSolutions != 1 || toppingSolutions != 1 {
				t.Errorf("%s/%s has %d base and %d topping solutions", variant.id, recipe.ID, baseSolutions, toppingSolutions)
			}
		}
	}
}

func TestPetMissionCalendarAlternatesAndRotatesDinner(t *testing.T) {
	date := time.Date(2026, 11, 28, 0, 0, 0, 0, time.FixedZone("MSK", 3*60*60))
	seen := make(map[string]bool)
	for range len(petDinnerVariants) {
		dinner := ScheduledPetMission(date, false)
		if dinner.Type != PetMissionDinner || seen[dinner.VariantID] {
			t.Fatalf("unexpected dinner on %s: %+v", date, dinner)
		}
		seen[dinner.VariantID] = true
		if ScheduledPetMission(date.Add(23*time.Hour), false).VariantID != dinner.VariantID {
			t.Fatalf("mission changed before midnight on %s", date)
		}
		date = date.AddDate(0, 0, 1)
		if lullaby := ScheduledPetMission(date, false); lullaby.Type != PetMissionLullaby {
			t.Fatalf("unexpected assignment on %s: %+v", date, lullaby)
		}
		date = date.AddDate(0, 0, 1)
	}
}

func TestComposeDinnerUsesWishReactionOnlyWhenRequested(t *testing.T) {
	withWish, found := FindPetMissionDefinition(PetMissionDinner, "orchard_toast_v2")
	if !found || !withWish.IsCompose() {
		t.Fatal("missing dinner catalog fixture")
	}
	first := PetMissionAnswer{BaseID: "oat_toast", BaseIngredientIDs: []string{"plum", "apple"}}
	second := PetMissionAnswer{MethodID: "oven", AdditionID: "oat_crumbs"}
	if !withWish.Accepts(1, first, nil) || !withWish.Accepts(2, second, &first) {
		t.Fatal("the second base must also offer both finishes")
	}
	wished := withWish.ResolveDinner(first, second)
	ordinaryDinner := *withWish.compose
	ordinaryDinner.Wish = nil
	ordinary := withWish
	ordinary.compose = &ordinaryDinner
	dish := ordinary.ResolveDinner(first, second)
	if dish == nil || wished == nil || dish.WishMet != nil || wished.WishMet == nil || !*wished.WishMet ||
		dish.Title != wished.Title || dish.Reaction == wished.Reaction {
		t.Fatalf("wrong reactions with and without the wish: %+v / %+v", wished, dish)
	}
}
