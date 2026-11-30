ALTER TABLE couple_pets ADD COLUMN resting boolean NOT NULL DEFAULT false;

ALTER TABLE couple_pet_missions
    ADD COLUMN dinner_result jsonb CHECK (
        dinner_result IS NULL OR (
            mission_type = 'dinner' AND second_answer IS NOT NULL AND jsonb_typeof(dinner_result) = 'object'
        )
    );

ALTER TABLE users
    ADD COLUMN avatar_preset_id text,
    ADD COLUMN avatar_version text,
    ADD COLUMN avatar_image bytea,
    ADD CONSTRAINT users_avatar_valid CHECK (
        (avatar_image IS NULL AND avatar_version IS NULL) OR (
            avatar_preset_id IS NULL AND avatar_image IS NOT NULL AND
            avatar_version IS NOT NULL AND avatar_version ~ '^[0-9a-f]{64}$'
        )
    );
