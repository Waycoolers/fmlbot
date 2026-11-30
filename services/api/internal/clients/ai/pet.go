package ai

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net/http"

	"github.com/Waycoolers/fmlbot/services/api/internal/domain"
)

func (c *Client) GeneratePetStory(ctx context.Context, prompt domain.PetStoryPrompt) (domain.PetStoryText, error) {
	var story domain.PetStoryText
	body, err := json.Marshal(prompt)
	if err != nil {
		return story, err
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, c.baseURL+"/api/v1/ai/pet-story", bytes.NewReader(body))
	if err != nil {
		return story, err
	}
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("X-Internal-Secret", c.secret)
	client := *c.client
	client.Timeout = max(client.Timeout, domain.PetStoryTimeout)
	res, err := client.Do(req)
	if err != nil {
		return story, err
	}
	defer res.Body.Close()
	if res.StatusCode != http.StatusOK {
		return story, fmt.Errorf("pet story returned status %d", res.StatusCode)
	}
	err = json.NewDecoder(io.LimitReader(res.Body, 64<<10)).Decode(&story)
	if err == nil && !story.Valid() {
		err = fmt.Errorf("invalid pet story result")
	}
	return story, err
}
