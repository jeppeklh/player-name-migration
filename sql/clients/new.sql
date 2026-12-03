-- Ved oprettelse og navneskift angives også -v display_name=...
\if :{?lookup}
    SELECT player_id, username, COALESCE(display_name, username) AS visible_name
    FROM players
    WHERE username = :'lookup';
\elif :{?create_login}
    INSERT INTO players (username, display_name)
    VALUES (:'create_login', :'display_name')
    RETURNING player_id, username, display_name;
\elif :{?rename_login}
    UPDATE players
    SET display_name = :'display_name'
    WHERE username = :'rename_login'
    RETURNING player_id, username, display_name;
\else
    \echo 'Vælg lookup, create_login eller rename_login.'
    \quit 2
\endif
