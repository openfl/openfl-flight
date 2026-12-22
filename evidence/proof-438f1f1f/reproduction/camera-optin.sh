#!/usr/bin/env bash
set -eo pipefail
. "$(dirname "$0")/env.sh"
lane=$1
target=linux
if [[ "$lane" == hl ]]; then target=hl; fi
export OPENFL_FLIGHT_TEST_BACKEND=sdl SDL_VIDEODRIVER=x11 SDL_VIDEO_DRIVER=x11 LIME_TEST_CAMERA=1
export LD_LIBRARY_PATH="/tmp/integration-flight-hx/.haxelib/lime/8,3,2/templates/bin/hl/Linux64:$LD_LIBRARY_PATH"
project="$p/lime-camera-$lane"
cd "$project"
code=0
timeout 180 xvfb-run -a "$project/bin/$target/bin/TestMain" > "$p/logs/lime-camera-optin-$lane-run.log" 2>&1 || code=$?
printf '%s\n' "$code" > "$p/logs/lime-camera-optin-$lane-run.exit"
exit "$code"
