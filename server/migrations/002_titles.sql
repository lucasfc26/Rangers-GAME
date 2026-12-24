-- The achievement whose title the player wears, or empty.
ALTER TABLE profiles ADD COLUMN title varchar(24) NOT NULL DEFAULT '';
