#!/usr/bin/env bash
set -eo pipefail
. "$(dirname "$0")/env.sh"
project="$p/lime-input-winit-hl"
export OPENFL_FLIGHT_TEST_BACKEND=winit SDL_VIDEODRIVER=x11 SDL_VIDEO_DRIVER=x11
export LD_LIBRARY_PATH="/tmp/integration-flight-hx/.haxelib/lime/8,3,2/templates/bin/hl/Linux64:$LD_LIBRARY_PATH"
grep -Fx -- '-D openfl_flight_winit=1' "$project/bin/hl/haxe/release.hxml" > "$p/logs/input-winit-define.txt"
grep -F -- '-D lime=8.4.0-rc.1' "$project/bin/hl/haxe/release.hxml" >> "$p/logs/input-winit-define.txt"
cd "$project"
code=0
timeout 900 xvfb-run -a "$project/bin/hl/bin/TestMain" > "$p/logs/lime-input-winit-hl-run.log" 2>&1 || code=$?
printf '%s\n' "$code" > "$p/logs/lime-input-winit-hl-run.exit"
exit "$code"
