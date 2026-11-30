package domain

import "slices"

type PetDinner struct {
	Compose      *PetDinnerCompose `json:"compose,omitempty"`
	BaseCards    []PetIngredient   `json:"base_cards,omitempty"`
	ToppingCards []PetIngredient   `json:"topping_cards,omitempty"`
	Recipes      []PetDinnerRecipe `json:"recipes,omitempty"`
	ToppingHint  string            `json:"topping_hint,omitempty"`
}

type PetIngredient struct {
	ID    string `json:"id"`
	Title string `json:"title"`
}

type PetDinnerRecipe struct {
	ID       string `json:"id"`
	Title    string `json:"title"`
	BaseHint string `json:"base_hint"`
}

type petDinnerRecipe struct {
	PetDinnerRecipe
	base        [2]string
	topping     string
	toppingHint string
}

type petDinnerVariant struct {
	id           string
	baseCards    []PetIngredient
	toppingCards []PetIngredient
	recipes      [2]petDinnerRecipe
}

var petDinnerVariants = [...]petDinnerVariant{
	{
		id: "garden_v1",
		baseCards: []PetIngredient{
			{ID: "cucumber", Title: "Огурец"}, {ID: "tomato", Title: "Помидор"},
			{ID: "apple", Title: "Яблоко"}, {ID: "pear", Title: "Груша"},
		},
		toppingCards: []PetIngredient{
			{ID: "mint", Title: "Мята"}, {ID: "dill", Title: "Укроп"}, {ID: "walnut", Title: "Грецкий орех"},
		},
		recipes: [2]petDinnerRecipe{
			{
				PetDinnerRecipe: PetDinnerRecipe{ID: "garden_salad", Title: "Овощной салат", BaseHint: "Возьми длинный зелёный овощ и круглый красный овощ."},
				base:            [2]string{"cucumber", "tomato"}, topping: "dill",
				toppingHint: "Выбери зелень с тонкими веточками, которую кладут в банку с солёными огурцами.",
			},
			{
				PetDinnerRecipe: PetDinnerRecipe{ID: "fruit_salad", Title: "Фруктовый салат", BaseHint: "Возьми круглый фрукт и фрукт с узкой верхушкой."},
				base:            [2]string{"apple", "pear"}, topping: "mint",
				toppingHint: "Добавь листочки с прохладным ароматом, как у освежающей жвачки.",
			},
		},
	},
	{
		id: "breakfast_v1",
		baseCards: []PetIngredient{
			{ID: "oats", Title: "Овсяные хлопья"}, {ID: "strawberry", Title: "Клубника"},
			{ID: "bread", Title: "Хлеб"}, {ID: "banana", Title: "Банан"},
		},
		toppingCards: []PetIngredient{
			{ID: "cinnamon", Title: "Корица"}, {ID: "yogurt", Title: "Йогурт"}, {ID: "honey", Title: "Мёд"},
		},
		recipes: [2]petDinnerRecipe{
			{
				PetDinnerRecipe: PetDinnerRecipe{ID: "berry_porridge", Title: "Каша с ягодами", BaseHint: "Найди хлопья для каши и красную ягоду с семечками снаружи."},
				base:            [2]string{"oats", "strawberry"}, topping: "honey",
				toppingHint: "Выбери сладкую добавку, которую делают пчёлы.",
			},
			{
				PetDinnerRecipe: PetDinnerRecipe{ID: "banana_toast", Title: "Банановый тост", BaseHint: "Возьми ломтик из буханки и длинный жёлтый фрукт."},
				base:            [2]string{"bread", "banana"}, topping: "cinnamon",
				toppingHint: "Выбери пряность, которую сворачивают в палочки из коры дерева.",
			},
		},
	},
	{
		id: "warm_bowls_v1",
		baseCards: []PetIngredient{
			{ID: "rice", Title: "Рис"}, {ID: "peas", Title: "Зелёный горошек"},
			{ID: "pumpkin", Title: "Тыква"}, {ID: "potato", Title: "Картофель"},
		},
		toppingCards: []PetIngredient{
			{ID: "croutons", Title: "Сухарики"}, {ID: "sesame", Title: "Кунжут"}, {ID: "cheese", Title: "Сыр"},
		},
		recipes: [2]petDinnerRecipe{
			{
				PetDinnerRecipe: PetDinnerRecipe{ID: "rice_bowl", Title: "Рис с горошком", BaseHint: "Найди белые зёрна для гарнира и круглые зелёные горошины."},
				base:            [2]string{"rice", "peas"}, topping: "sesame",
				toppingHint: "Посыпь блюдо мелкими семенами, которые часто бывают сверху на булочке.",
			},
			{
				PetDinnerRecipe: PetDinnerRecipe{ID: "pumpkin_soup", Title: "Тыквенный суп", BaseHint: "Возьми большой оранжевый плод и клубень, из которого делают пюре."},
				base:            [2]string{"pumpkin", "potato"}, topping: "croutons",
				toppingHint: "Добавь кубики подсушенного хлеба, чтобы в супе появилось что-то хрустящее.",
			},
		},
	},
}

func dinnerMission(variant *petDinnerVariant) PetMissionDefinition {
	return PetMissionDefinition{Type: PetMissionDinner, VariantID: variant.id, ContentVersion: 1, dinner: variant}
}

func (v *petDinnerVariant) recipe(id string) *petDinnerRecipe {
	for i := range v.recipes {
		if v.recipes[i].ID == id {
			return &v.recipes[i]
		}
	}
	return nil
}

func (v *petDinnerVariant) accepts(turn int, answer PetMissionAnswer, first *PetMissionAnswer) bool {
	if len(answer.Notes) != 0 {
		return false
	}
	if turn == 1 {
		recipe := v.recipe(answer.RecipeID)
		base := answer.BaseIngredientIDs
		return recipe != nil && answer.ToppingIngredientID == "" && len(base) == 2 &&
			base[0] != base[1] && slices.Contains(recipe.base[:], base[0]) && slices.Contains(recipe.base[:], base[1])
	}
	if first == nil || answer.RecipeID != "" || len(answer.BaseIngredientIDs) != 0 {
		return false
	}
	recipe := v.recipe(first.RecipeID)
	return recipe != nil && answer.ToppingIngredientID == recipe.topping
}

func (d PetMissionDefinition) DinnerDisplay(toppingRecipeID string) *PetDinner {
	variant := d.dinner
	display := &PetDinner{
		BaseCards:    slices.Clone(variant.baseCards),
		ToppingCards: slices.Clone(variant.toppingCards),
		Recipes:      make([]PetDinnerRecipe, 0, len(variant.recipes)),
	}
	for _, recipe := range variant.recipes {
		display.Recipes = append(display.Recipes, recipe.PetDinnerRecipe)
	}
	if recipe := variant.recipe(toppingRecipeID); recipe != nil {
		display.ToppingHint = recipe.toppingHint
	}
	return display
}
