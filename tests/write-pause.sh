echo '=== Kort skrivestop ==='
initial_state skrivestop

# Hvert klientkald har afsluttet sin transaktion, når næste linje køres.
db -c 'REVOKE INSERT, UPDATE ON players FROM game_client'
db -1 -f database/migrations/01_expand.sql \
      -f database/migrations/02_backfill.sql \
      -f database/migrations/03_contract.sql
check 'Rækker med tomt navnefelt før genåbning' 0 missing
check 'Opslag fra v1 før genåbning' '1 | konto_01' client v1 -v lookup=konto_01
check 'Opslag fra v2 før genåbning' '1 | konto_01 | konto_01' client v2 -v lookup=konto_01
reject 'Oprettelse fra v1 under skrivestop' 42501 client v1 -v create_login=pause
reject 'Oprettelse fra v2 under skrivestop' 42501 client v2 -v create_login=pause -v display_name=Pause
reject 'Navneskift under skrivestop' 42501 client v2 -v rename_login=konto_01 -v display_name=Pause
db -c 'GRANT INSERT, UPDATE ON players TO game_client'
final_checks
