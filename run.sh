#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

docker run --rm --network none --user postgres --workdir /case \
    --mount "type=bind,source=$PWD/database,target=/case/database,readonly" \
    --mount "type=bind,source=$PWD/clients,target=/case/clients,readonly" \
    --mount "type=bind,source=$PWD/tests,target=/case/tests,readonly" \
    --entrypoint bash postgres:17 tests/run.sh
