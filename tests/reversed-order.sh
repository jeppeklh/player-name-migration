echo '=== Kontrol med omvendt rækkefølge ==='
initial_state omvendt

db -f database/migrations/01_expand.sql -f database/migrations/02_backfill.sql
check 'Manglende før contract' 0 missing
db -f database/migrations/03_contract.sql
reject 'Oprettelse fra v1 efter vellykket contract' 23502 client v1 -v create_login=konto_03
check 'Ingen halvoprettet konto efter fejl' 0 db -c "SELECT count(*) FROM players WHERE username = 'konto_03'"
