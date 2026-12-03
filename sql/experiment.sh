#!/usr/bin/env bash
set -euo pipefail
cd /case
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
    db -U game_client -f "clients/$version.sql" "$@"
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
    db -f start.sql
    check 'Gammelt opslag fra start' '1 | konto_01' client old -v lookup=konto_01
    check 'Gammel oprettelse fra start' '2 | konto_02' client old -v create_login=konto_02
    reject 'Nyt opslag før expand' 42703 client new -v lookup=konto_01
    reject 'Ny oprettelse før expand' 42703 client new -v create_login=tidlig -v display_name=Visning
}
final_checks() {
    check 'Gammelt opslag efter contract' '1 | konto_01' client old -v lookup=konto_01
    reject 'Gammel oprettelse efter contract' 23502 client old -v create_login=gammel_slut
    check 'Navneskift på oprindelig konto' '1 | konto_01 | Valgt navn' client new -v rename_login=konto_01 -v 'display_name=Valgt navn'
    check 'Nyt opslag med oprindeligt login' '1 | konto_01 | Valgt navn' client new -v lookup=konto_01
    client new -v create_login=ny_slut -v 'display_name=Valgt navn'
    check 'To konti med samme visningsnavn' 2 db -c "SELECT count(*) FROM players WHERE display_name = 'Valgt navn'"
    reject 'Oprettelse med eksisterende login' 23505 client new -v create_login=konto_01 -v display_name=Dublet
    check 'Det oprindelige login peger stadig på samme konto' '1 | konto_01 | Valgt navn' client new -v lookup=konto_01
}
db -d postgres -c 'SHOW server_version'
db -d postgres -c 'CREATE ROLE game_client LOGIN'

echo '=== Kort skrivestop ==='
initial_state skrivestop
# Hvert klientkald har afsluttet sin transaktion, når næste linje køres.
db -c 'REVOKE INSERT, UPDATE ON players FROM game_client'
db -1 -f migrations/01_expand.sql -f migrations/02_backfill.sql -f migrations/03_contract.sql
check 'Rækker uden visningsnavn før genåbning' 0 missing
check 'Gammelt opslag før genåbning' '1 | konto_01' client old -v lookup=konto_01
check 'Nyt opslag før genåbning' '1 | konto_01 | konto_01' client new -v lookup=konto_01
reject 'Gammel oprettelse under skrivestop' 42501 client old -v create_login=pause
reject 'Ny oprettelse under skrivestop' 42501 client new -v create_login=pause -v display_name=Pause
reject 'Navneskift under skrivestop' 42501 client new -v rename_login=konto_01 -v display_name=Pause
db -c 'GRANT INSERT, UPDATE ON players TO game_client'
final_checks

echo '=== Trinvis migration ==='
initial_state trinvis
db -f migrations/01_expand.sql
check 'Nyt opslag med fallback før backfill' '1 | konto_01 | konto_01' client new -v lookup=konto_01
db -f migrations/02_backfill.sql
check 'Manglende efter første backfill' 0 missing
check 'Gammel oprettelse efter backfill' '3 | sen_konto' client old -v create_login=sen_konto
check 'Ny oprettelse under overlap' '4 | ny_konto | Eget navn' client new -v create_login=ny_konto -v 'display_name=Eget navn'
check 'Nyt navneskift under overlap' '1 | konto_01 | Valgt navn' client new -v rename_login=konto_01 -v 'display_name=Valgt navn'
check 'Gammelt opslag efter navneskift' '1 | konto_01' client old -v lookup=konto_01
check 'Nyt opslag på konto oprettet med gammel backendkode' '3 | sen_konto | sen_konto' client new -v lookup=sen_konto
check 'Samme række i tabellen' '3 | sen_konto | NULL' db -c "SELECT * FROM players WHERE username = 'sen_konto'"
check 'Manglende efter sen oprettelse' 1 missing
reject 'For tidlig contract' 23502 db -f migrations/03_contract.sql

# Alle kald er afsluttet. Fra nu af sendes kun nye skrivninger i normal drift.
db -f migrations/02_backfill.sql
check 'Manglende efter sidste backfill' 0 missing
check 'Sen konto efter sidste backfill' '3 | sen_konto | sen_konto' client new -v lookup=sen_konto
check 'Selvvalgt navn efter sidste backfill' '1 | konto_01 | Valgt navn' client new -v lookup=konto_01
db -f migrations/03_contract.sql
final_checks

echo '=== Kontrol med omvendt rækkefølge ==='
initial_state omvendt
db -f migrations/01_expand.sql -f migrations/02_backfill.sql
check 'Manglende før contract' 0 missing
db -f migrations/03_contract.sql
reject 'Sen gammel oprettelse efter vellykket contract' 23502 client old -v create_login=sen_konto
check 'Ingen halvoprettet konto efter fejl' 0 db -c "SELECT count(*) FROM players WHERE username = 'sen_konto'"
echo 'Alle kontroller bestod.'
