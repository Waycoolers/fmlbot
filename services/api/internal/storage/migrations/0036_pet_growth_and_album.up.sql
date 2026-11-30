ALTER TABLE couple_pets
    ADD COLUMN appearance text,
    ADD COLUMN hatched_at timestamptz,
    ADD COLUMN grown_at timestamptz,
    ADD COLUMN adult_at timestamptz,
    ADD COLUMN first_favorite text NOT NULL DEFAULT '',
    ADD COLUMN second_favorite text NOT NULL DEFAULT '';

WITH evidence AS (
    SELECT pet_id, min(day) AS day
    FROM (
        SELECT pet_id, care_day AS day FROM couple_pet_care
        UNION ALL
        SELECT pet_id, mission_day AS day FROM couple_pet_missions
    ) days
    GROUP BY pet_id
)
UPDATE couple_pets p
SET appearance = p.species,
    hatched_at = LEAST(now(), (
        SELECT (day + 1)::timestamp AT TIME ZONE 'Europe/Moscow'
        FROM evidence WHERE pet_id = p.id
    ))
WHERE species IS NOT NULL;

ALTER TABLE couple_pets
    ADD CHECK ((species IS NULL) = (hatched_at IS NULL)),
    ADD CHECK ((species IS NULL) = (appearance IS NULL)),
    ADD CHECK (grown_at IS NULL OR (hatched_at IS NOT NULL AND grown_at >= hatched_at)),
    ADD CHECK (adult_at IS NULL OR (grown_at IS NOT NULL AND adult_at >= grown_at));

CREATE TABLE couple_pet_strokes (
    pet_id bigint NOT NULL REFERENCES couple_pets(id) ON DELETE CASCADE,
    care_day date NOT NULL,
    by_first_user boolean NOT NULL,
    stroked_at timestamptz NOT NULL,
    PRIMARY KEY (pet_id, care_day, by_first_user)
);

INSERT INTO couple_pet_strokes (pet_id, care_day, by_first_user, stroked_at)
SELECT pet_id, care_day, by_first_user, LEAST(now(), (care_day + 1)::timestamp AT TIME ZONE 'Europe/Moscow')
FROM couple_pet_care WHERE action = 'stroke';

CREATE TABLE couple_pet_activities (
    pet_id bigint NOT NULL REFERENCES couple_pets(id) ON DELETE CASCADE,
    source text NOT NULL,
    activity_id text NOT NULL,
    completed_at timestamptz NOT NULL,
    PRIMARY KEY (pet_id, source)
);

CREATE INDEX couple_pet_activity_time ON couple_pet_activities (pet_id, completed_at);

INSERT INTO couple_pet_activities (pet_id, source, activity_id, completed_at)
SELECT pet_id, 'mission:' || to_char(mission_day, 'YYYY-MM-DD'), mission_type,
    LEAST(now(), (mission_day + 1)::timestamp AT TIME ZONE 'Europe/Moscow')
FROM couple_pet_missions WHERE second_answer IS NOT NULL;

CREATE TABLE couple_pet_album (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    pet_id bigint NOT NULL REFERENCES couple_pets(id) ON DELETE CASCADE,
    event_key text NOT NULL,
    kind text NOT NULL CHECK (kind IN ('hatch', 'growth', 'story', 'journey', 'souvenir')),
    content_id text NOT NULL,
    title text NOT NULL,
    text text NOT NULL DEFAULT '',
    occurred_at timestamptz NOT NULL,
    round_id bigint,
    outcome_id text NOT NULL DEFAULT '',
    on_shelf boolean NOT NULL DEFAULT false,
    CHECK (NOT on_shelf OR kind = 'souvenir'),
    UNIQUE (pet_id, event_key)
);

CREATE INDEX couple_pet_album_page ON couple_pet_album (pet_id, id DESC);

INSERT INTO couple_pet_album (pet_id, event_key, kind, content_id, title, occurred_at)
SELECT id, 'hatch', 'hatch', appearance, 'Вылупление', hatched_at
FROM couple_pets WHERE hatched_at IS NOT NULL;
