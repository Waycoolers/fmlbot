CREATE TABLE couple_pet_rounds (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    pet_id bigint NOT NULL REFERENCES couple_pets(id) ON DELETE CASCADE,
    kind text NOT NULL CHECK (kind IN ('story', 'quiz', 'walk', 'lighthouse')),
    offer_day date,
    content_id text NOT NULL,
    content_version integer NOT NULL CHECK (content_version > 0),
    snapshot jsonb NOT NULL CHECK (jsonb_typeof(snapshot) = 'object'),
    moves jsonb NOT NULL DEFAULT '[]' CHECK (jsonb_typeof(moves) = 'array'),
    result jsonb CHECK (jsonb_typeof(result) = 'object'),
    completed_at timestamptz,
    generation_status text NOT NULL DEFAULT '' CHECK (generation_status IN ('', 'pending', 'working', 'failed', 'ready')),
    generation_attempt bigint NOT NULL DEFAULT 0,
    lease_until timestamptz,
    CHECK ((offer_day IS NOT NULL) = (kind IN ('story', 'quiz'))),
    CHECK ((generation_status = '') OR (kind = 'story' AND completed_at IS NOT NULL)),
    CHECK ((generation_status = 'working') = (lease_until IS NOT NULL))
);

CREATE UNIQUE INDEX couple_pet_round_daily ON couple_pet_rounds (pet_id, kind, offer_day) WHERE offer_day IS NOT NULL;
CREATE UNIQUE INDEX couple_pet_round_once ON couple_pet_rounds (pet_id, kind) WHERE offer_day IS NULL;
CREATE UNIQUE INDEX couple_pet_quiz_open ON couple_pet_rounds (pet_id) WHERE kind = 'quiz' AND completed_at IS NULL;
CREATE INDEX couple_pet_story_queue ON couple_pet_rounds (id) WHERE generation_status IN ('pending', 'working');

CREATE TABLE couple_pet_seen_cards (
    pet_id bigint NOT NULL REFERENCES couple_pets(id) ON DELETE CASCADE,
    deck_id text NOT NULL,
    card_id text NOT NULL,
    seen_at timestamptz NOT NULL,
    PRIMARY KEY (pet_id, deck_id, card_id)
);
