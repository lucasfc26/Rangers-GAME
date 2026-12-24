CREATE TABLE accounts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  token_hash char(64) NOT NULL UNIQUE,
  created_at timestamptz NOT NULL DEFAULT now()
);

-- What other players see, including the chosen cosmetic character.
CREATE TABLE profiles (
  account_id uuid PRIMARY KEY REFERENCES accounts (id) ON DELETE CASCADE,
  name varchar(16) NOT NULL,
  character varchar(24) NOT NULL,
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE matches (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  map varchar(40) NOT NULL,
  mode varchar(40) NOT NULL,
  duration_seconds integer NOT NULL,
  played_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE match_players (
  match_id bigint NOT NULL REFERENCES matches (id) ON DELETE CASCADE,
  slot smallint NOT NULL,
  account_id uuid REFERENCES accounts (id) ON DELETE SET NULL,
  name varchar(16) NOT NULL,
  character varchar(24) NOT NULL,
  team smallint NOT NULL,
  placement smallint NOT NULL,
  won boolean NOT NULL,
  eliminations smallint NOT NULL,
  deaths smallint NOT NULL,
  falls smallint NOT NULL,
  arrows_fired integer NOT NULL,
  arrows_hit integer NOT NULL,
  PRIMARY KEY (match_id, slot)
);
CREATE INDEX match_players_by_account ON match_players (account_id, match_id DESC);
