ALTER TABLE users
    DROP CONSTRAINT users_avatar_valid,
    DROP COLUMN avatar_image,
    DROP COLUMN avatar_version,
    DROP COLUMN avatar_preset_id;

ALTER TABLE couple_pet_missions DROP COLUMN dinner_result;
ALTER TABLE couple_pets DROP COLUMN resting;
