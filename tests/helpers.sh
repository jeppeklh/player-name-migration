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
