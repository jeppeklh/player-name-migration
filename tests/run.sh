#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C PGHOST=/tmp
data=$(mktemp -d)
pg_bin=$(pg_config --bindir)
"$pg_bin/initdb" -D "$data" --auth-local=trust --encoding=UTF8 --no-locale >/dev/null
"$pg_bin/pg_ctl" -D "$data" -l "$data/server.log" -o "-c listen_addresses='' -k /tmp" -w start >/dev/null
trap '"$pg_bin/pg_ctl" -D "$data" -m fast -w stop >/dev/null' EXIT

db() {
    psql -X -qAt -F ' | ' -P null=NULL -v ON_ERROR_STOP=1 -v VERBOSITY=verbose "$@"
}
client() {
    local version=$1
    shift
    db -U game_client -f "clients/account-service-$version.sql" "$@"
}
check() {
    local title=$1 expected=$2 actual
    shift 2
    actual=$("$@")
    if [[ "$actual" != "$expected" ]]; then
        printf 'Uventet resultat ved %s\nForventet: %s\nFaktisk: %s\n' "$title" "$expected" "$actual" >&2
        exit 1
    fi
    printf '%s → %s\n' "$title" "$actual"
}
reject() {
    local title=$1 expected=$2 output
    shift 2
    if output=$("$@" 2>&1); then
        printf 'Forventede afvisning ved %s\n' "$title" >&2
        exit 1
    fi
    if [[ "$output" != *"ERROR:  $expected:"* ]]; then
        printf '%s\n' "$output" >&2
        exit 1
    fi
    printf '%s → %s\n' "$title" "$(sed -n 's/^.*ERROR:  //p' <<< "$output")"
}
missing() {
    db -c 'SELECT count(*) FROM players WHERE display_name IS NULL'
}
initial_state() {
    createdb "$1"
    export PGDATABASE=$1
    db -f database/schema.sql -f database/seed.sql
    check 'Opslag fra v1 fra start' '1 | konto_01' client v1 -v lookup=konto_01
    check 'Oprettelse fra v1 fra start' '2 | konto_02' client v1 -v create_login=konto_02
    reject 'Opslag fra v2 før expand' 42703 client v2 -v lookup=konto_01
    reject 'Oprettelse fra v2 før expand' 42703 client v2 -v create_login=tidlig -v display_name=Visning
}
final_checks() {
    check 'Opslag fra v1 efter contract' '1 | konto_01' client v1 -v lookup=konto_01
    reject 'Oprettelse fra v1 efter contract' 23502 client v1 -v create_login=gammel_slut
    check 'Navneskift på oprindelig konto' '1 | konto_01 | Valgt navn' client v2 -v rename_login=konto_01 -v 'display_name=Valgt navn'
    check 'Opslag fra v2 med oprindeligt login' '1 | konto_01 | Valgt navn' client v2 -v lookup=konto_01
    client v2 -v create_login=ny_slut -v 'display_name=Valgt navn'
    check 'To konti med samme navn i spillet' 2 db -c "SELECT count(*) FROM players WHERE display_name = 'Valgt navn'"
    reject 'Oprettelse med eksisterende login' 23505 client v2 -v create_login=konto_01 -v display_name=Dublet
    check 'Det oprindelige login peger stadig på samme konto' '1 | konto_01 | Valgt navn' client v2 -v lookup=konto_01
}
db -d postgres -c 'SHOW server_version'
db -d postgres -c 'CREATE ROLE game_client LOGIN'

echo '=== Kort skrivestop ==='
initial_state skrivestop
# Hvert klientkald har afsluttet sin transaktion, når næste linje køres.
db -c 'REVOKE INSERT, UPDATE ON players FROM game_client'
db -1 -f database/migrations/01_expand.sql -f database/migrations/02_backfill.sql -f database/migrations/03_contract.sql
check 'Rækker med tomt navnefelt før genåbning' 0 missing
check 'Opslag fra v1 før genåbning' '1 | konto_01' client v1 -v lookup=konto_01
check 'Opslag fra v2 før genåbning' '1 | konto_01 | konto_01' client v2 -v lookup=konto_01
reject 'Oprettelse fra v1 under skrivestop' 42501 client v1 -v create_login=pause
reject 'Oprettelse fra v2 under skrivestop' 42501 client v2 -v create_login=pause -v display_name=Pause
reject 'Navneskift under skrivestop' 42501 client v2 -v rename_login=konto_01 -v display_name=Pause
db -c 'GRANT INSERT, UPDATE ON players TO game_client'
final_checks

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

# Alle kald er afsluttet. Fra nu af sendes kun nye skrivninger i normal drift.
db -f database/migrations/02_backfill.sql
check 'Manglende efter sidste backfill' 0 missing
check 'Sen konto efter sidste backfill' '3 | konto_03 | konto_03' client v2 -v lookup=konto_03
check 'Selvvalgt navn efter sidste backfill' '1 | konto_01 | Valgt navn' client v2 -v lookup=konto_01
db -f database/migrations/03_contract.sql
final_checks

echo '=== Kontrol med omvendt rækkefølge ==='
initial_state omvendt
db -f database/migrations/01_expand.sql -f database/migrations/02_backfill.sql
check 'Manglende før contract' 0 missing
db -f database/migrations/03_contract.sql
reject 'Oprettelse fra v1 efter vellykket contract' 23502 client v1 -v create_login=konto_03
check 'Ingen halvoprettet konto efter fejl' 0 db -c "SELECT count(*) FROM players WHERE username = 'konto_03'"
echo 'Alle kontroller bestod.'
