#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$p/../.." && pwd)
cd "$root"
. build/quimby-flight-08/gate-env.sh
mount --bind "$p" /tmp/quimby-4dadb6ed
p=/tmp/quimby-4dadb6ed
cd "$p/lime-unit/flight-hl-previous-coverage/bin/hl/bin"
runtime=/tmp/integration-flight-hx/.haxelib/lime/8,3,2/templates/bin/hl/Linux64
export LD_LIBRARY_PATH="$PWD:$p/lime-unit/native-libs:$runtime:$LD_LIBRARY_PATH"
export SDL_AUDIODRIVER=dummy SDL_AUDIO_DRIVER=dummy SDL_VIDEODRIVER=x11 SDL_VIDEO_DRIVER=x11
code=0
xvfb-run -a env "_=$FLIGHT_HL_RUNTIME" "$FLIGHT_HL_RUNTIME" app.hl > "$p/logs/lime-unit-flight-hl-direct-run.log" 2>&1 || code=$?
printf '%s\n' "$code" > "$p/logs/lime-unit-flight-hl-direct-run.exit"
