#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

echo 'Starter PostgreSQL og afprøver begge migrationsstrategier …'
# Vis et kort udsnit af samme kørsel, som leverer den fulde forsøgslog.
./run.sh | awk '
    /^=== / { rolling = ($0 == "=== Trinvis migration ===") }
    rolling && /^(Manglende efter (første backfill|sen oprettelse|sidste backfill)|Samme række i tabellen|Nyt opslag på konto oprettet med gammel backendkode|For tidlig contract|Selvvalgt navn efter sidste backfill) →/ { print; fflush() }
    /^Alle kontroller bestod\.$/ { print }
'
