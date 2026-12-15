#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C PGHOST=/tmp
data=$(mktemp -d)
pg_bin=$(pg_config --bindir)
"$pg_bin/initdb" -D "$data" --auth-local=trust --encoding=UTF8 --no-locale >/dev/null
"$pg_bin/pg_ctl" -D "$data" -l "$data/server.log" -o "-c listen_addresses='' -k /tmp" -w start >/dev/null
trap '"$pg_bin/pg_ctl" -D "$data" -m fast -w stop >/dev/null' EXIT

source tests/helpers.sh

db -d postgres -c 'SHOW server_version'
db -d postgres -c 'CREATE ROLE game_client LOGIN'

source tests/write-pause.sh
source tests/rolling-migration.sh
source tests/reversed-order.sh

echo 'Alle kontroller bestod.'
