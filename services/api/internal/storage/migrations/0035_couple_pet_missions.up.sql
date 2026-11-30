CREATE TABLE couple_pet_missions (
    pet_id bigint NOT NULL REFERENCES couple_pets(id) ON DELETE CASCADE,
    mission_day date NOT NULL,
    mission_type text NOT NULL CHECK (mission_type IN ('dinner', 'lullaby')),
    variant_id text NOT NULL CHECK (variant_id <> ''),
    first_by_first_user boolean NOT NULL,
    first_answer jsonb NOT NULL CHECK (jsonb_typeof(first_answer) = 'object'),
    second_answer jsonb CHECK (jsonb_typeof(second_answer) = 'object'),
    PRIMARY KEY (pet_id, mission_day)
);
