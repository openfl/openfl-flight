#!/usr/bin/env bash
set -eo pipefail
. "$(dirname "$0")/env.sh"
cd "$p/product"
out="$FLIGHT_GATE_OUT/public-clipboard-native/hl"
code=0
env OPENFL_FLIGHT_TEST_BACKEND=sdl LD_LIBRARY_PATH="$out:$LD_LIBRARY_PATH" \
  xvfb-run -a test/display-smoke/check-public-clipboard.sh "$FLIGHT_HL_RUNTIME" "$out/app.hl" \
  > "$p/logs/clipboard-hl-sdl-replay.log" 2>&1 || code=$?
printf '%s\n' "$code" > "$p/logs/clipboard-hl-sdl-replay.exit"
exit "$code"
