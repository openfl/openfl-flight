#!/usr/bin/env bash
set -euo pipefail
. "$(dirname "$0")/env.sh"
cd "$p/sources/flight"
CARGO_NET_OFFLINE=false cargo fetch --locked > "$agent/repo/evidence/proof-f2c547ed/logs/cargo-fetch.log" 2>&1
cd "$p/product"
export CARGO_NET_OFFLINE=true
unset CARGO_TARGET_DIR
node scripts/build-flight-desktop.mjs "$FLIGHT_HX_ROOT" "$HASHLINK_INCLUDE" "$FLIGHT_DESKTOP_PACKAGE"
