#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

# Kun forsøgets SQL-mappe er synlig i containeren. Alle data lever i /tmp.
docker run --rm --network none --user postgres \
    --mount "type=bind,source=$PWD/sql,target=/case,readonly" \
    --entrypoint bash postgres:17 /case/experiment.sh
