CREATE TABLE players (
    player_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    username text NOT NULL UNIQUE
);

INSERT INTO players (username) VALUES ('konto_01');

GRANT SELECT, INSERT, UPDATE ON players TO game_client;
GRANT USAGE ON SCHEMA public TO game_client;
