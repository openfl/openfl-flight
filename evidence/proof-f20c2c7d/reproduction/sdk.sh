#!/usr/bin/env bash
set -eo pipefail
. "$(dirname "$0")/env.sh"
cd "$p/product"
export CARGO_NET_OFFLINE=true
node scripts/check-flight-source-patches.mjs "$FLIGHT_HX_ROOT" > "$p/logs/source-patches.log" 2>&1
node scripts/build-flight-desktop.mjs "$FLIGHT_HX_ROOT" "$HASHLINK_INCLUDE" "$FLIGHT_DESKTOP_PACKAGE"
