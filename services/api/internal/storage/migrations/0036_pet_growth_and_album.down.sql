DROP TABLE couple_pet_album;
DROP TABLE couple_pet_activities;
DROP TABLE couple_pet_strokes;

ALTER TABLE couple_pets
    DROP COLUMN second_favorite,
    DROP COLUMN first_favorite,
    DROP COLUMN adult_at,
    DROP COLUMN grown_at,
    DROP COLUMN hatched_at,
    DROP COLUMN appearance;
