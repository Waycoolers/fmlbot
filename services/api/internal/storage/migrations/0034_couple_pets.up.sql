CREATE TABLE couple_pets (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    first_user_id bigint NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
    second_user_id bigint NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
    pair_version bigint NOT NULL CHECK (pair_version >= 0),
    first_warmed boolean NOT NULL DEFAULT false,
    second_warmed boolean NOT NULL DEFAULT false,
    first_hatch_seen boolean NOT NULL DEFAULT false,
    second_hatch_seen boolean NOT NULL DEFAULT false,
    species text CHECK (species IN ('fox', 'puppy', 'winged_dragon')),
    name text CHECK (char_length(name) BETWEEN 1 AND 40),
    balance bigint NOT NULL DEFAULT 0 CHECK (balance >= 0),
    CHECK (first_user_id < second_user_id),
    CHECK ((species IS NOT NULL) = (first_warmed AND second_warmed)),
    CHECK (species IS NOT NULL OR (name IS NULL AND balance = 0 AND NOT first_hatch_seen AND NOT second_hatch_seen)),
    UNIQUE (first_user_id, second_user_id, pair_version)
);

CREATE INDEX couple_pets_second_user_idx ON couple_pets (second_user_id);

CREATE TABLE couple_pet_care (
    pet_id bigint NOT NULL REFERENCES couple_pets(id) ON DELETE CASCADE,
    care_day date NOT NULL,
    by_first_user boolean NOT NULL,
    action text NOT NULL CHECK (action IN ('feed', 'play', 'stroke')),
    PRIMARY KEY (pet_id, care_day, by_first_user, action)
);

CREATE TABLE couple_pet_purchases (
    pet_id bigint NOT NULL REFERENCES couple_pets(id) ON DELETE CASCADE,
    item_id text NOT NULL CHECK (item_id IN ('ball', 'bed', 'star_lamp')),
    PRIMARY KEY (pet_id, item_id)
);
