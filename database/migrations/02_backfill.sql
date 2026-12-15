UPDATE players
SET display_name = username
WHERE display_name IS NULL;
