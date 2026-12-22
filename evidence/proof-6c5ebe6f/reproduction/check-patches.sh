#!/usr/bin/env bash
set -eo pipefail
. "$(dirname "$0")/env.sh"
cd "$p/product"
node scripts/check-flight-source-patches.mjs "$FLIGHT_HX_ROOT"
