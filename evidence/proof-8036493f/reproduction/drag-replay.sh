#!/usr/bin/env bash
set -eo pipefail
. "$(dirname "$0")/env.sh"
cd "$p/product"
out="$p/apps/LimeDragProbe-hl"
export OPENFL_FLIGHT_TEST_BACKEND=sdl LD_LIBRARY_PATH="$out:$LD_LIBRARY_PATH" LC_ALL=C
code=0
timeout 120 xvfb-run -a sh -x test/display-smoke/check-native-lime-drag.sh \
  "$FLIGHT_HL_RUNTIME" "$out/app.hl" > "$p/logs/drag-hl-sdl-replay.log" 2>&1 || code=$?
printf '%s\n' "$code" > "$p/logs/drag-hl-sdl-replay.exit"
