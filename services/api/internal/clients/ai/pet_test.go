package ai

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"reflect"
	"testing"

	"github.com/Waycoolers/fmlbot/services/api/internal/domain"
)

func TestGeneratePetStorySendsQuestionAnswerPairs(t *testing.T) {
	prompt := domain.PetStoryPrompt{Pairs: []domain.PetStoryDetail{
		{Question: "Где начинается сказка?", Answer: "у Фёклы на подоконнике"},
		{Question: "Кто появляется?", Answer: "промокшего гуся Гавриила"},
		{Question: "Какой предмет пригодится?", Answer: "чайником с обратным свистком"},
		{Question: "Кто главный герой?", Answer: "ёж Ефим Палыч"},
		{Question: "С чем пришёл гость?", Answer: "за украденным запахом корицы"},
		{Question: "Чем закончится ночь?", Answer: "обменом снами у остывшей печи"},
	}}
	story := domain.PetStoryText{Title: "Обратный свисток", Text: "Тестовый ответ AI-сервиса."}
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodPost || r.URL.Path != "/api/v1/ai/pet-story" ||
			r.Header.Get("Content-Type") != "application/json" || r.Header.Get("X-Internal-Secret") != "test-secret" {
			t.Errorf("unexpected AI request: %s %s", r.Method, r.URL)
		}
		var got domain.PetStoryPrompt
		if err := json.NewDecoder(r.Body).Decode(&got); err != nil || !reflect.DeepEqual(got, prompt) {
			t.Errorf("unexpected AI payload: %+v (%v)", got, err)
		}
		if err := json.NewEncoder(w).Encode(story); err != nil {
			t.Error(err)
		}
	}))
	defer server.Close()
	client := &Client{baseURL: server.URL, client: server.Client(), secret: "test-secret"}
	result, err := client.GeneratePetStory(context.Background(), prompt)
	if err != nil || result != story {
		t.Fatalf("unexpected story: %+v (%v)", result, err)
	}
}
