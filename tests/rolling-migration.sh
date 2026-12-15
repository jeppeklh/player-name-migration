echo '=== Trinvis migration ==='
initial_state trinvis

db -f database/migrations/01_expand.sql
check 'Opslag fra v2 med fallback før backfill' '1 | konto_01 | konto_01' client v2 -v lookup=konto_01
db -f database/migrations/02_backfill.sql
check 'Manglende efter første backfill' 0 missing
check 'Oprettelse fra v1 efter backfill' '3 | konto_03' client v1 -v create_login=konto_03
check 'Oprettelse fra v2 under overlap' '4 | ny_konto | Eget navn' client v2 -v create_login=ny_konto -v 'display_name=Eget navn'
check 'Navneskift fra v2 under overlap' '1 | konto_01 | Valgt navn' client v2 -v rename_login=konto_01 -v 'display_name=Valgt navn'
check 'Opslag fra v1 efter navneskift' '1 | konto_01' client v1 -v lookup=konto_01
check 'Opslag fra v2 på konto 3' '3 | konto_03 | konto_03' client v2 -v lookup=konto_03
check 'Samme række i tabellen' '3 | konto_03 | NULL' db -c "SELECT * FROM players WHERE username = 'konto_03'"
check 'Manglende efter sen oprettelse' 1 missing
reject 'For tidlig contract' 23502 db -f database/migrations/03_contract.sql

# V1 er udfaset, og den sidste oprettelse fra v1 er afsluttet.
db -f database/migrations/02_backfill.sql
check 'Manglende efter sidste backfill' 0 missing
check 'Sen konto efter sidste backfill' '3 | konto_03 | konto_03' client v2 -v lookup=konto_03
check 'Selvvalgt navn efter sidste backfill' '1 | konto_01 | Valgt navn' client v2 -v lookup=konto_01
db -f database/migrations/03_contract.sql
final_checks
