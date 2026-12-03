-- Angiv login som enten -v lookup=... eller -v create_login=...
\if :{?lookup}
    SELECT player_id, username
    FROM players
    WHERE username = :'lookup';
\elif :{?create_login}
    INSERT INTO players (username)
    VALUES (:'create_login')
    RETURNING player_id, username;
\else
    \echo 'Vælg lookup eller create_login.'
    \quit 2
\endif
