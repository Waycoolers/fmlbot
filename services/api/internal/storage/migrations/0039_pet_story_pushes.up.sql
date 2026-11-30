CREATE TABLE pet_story_push_deliveries (
    round_id bigint NOT NULL REFERENCES couple_pet_rounds(id) ON DELETE CASCADE,
    recipient_id bigint NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
    album_entry_id bigint NOT NULL REFERENCES couple_pet_album(id) ON DELETE CASCADE,
    next_attempt_at timestamptz NOT NULL,
    processed_at timestamptz,
    delivered_at timestamptz,
    PRIMARY KEY (round_id, recipient_id),
    CHECK (delivered_at IS NULL OR processed_at IS NOT NULL)
);

CREATE INDEX pet_story_push_due ON pet_story_push_deliveries (next_attempt_at, round_id, recipient_id)
    WHERE processed_at IS NULL;
