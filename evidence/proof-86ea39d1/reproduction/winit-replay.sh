#!/usr/bin/env bash
set -eo pipefail
. "$(dirname "$0")/env.sh"
project="$p/lime-input-winit-hl"
export HAXELIB_PATH="$project/.haxelib"
export OPENFL_FLIGHT_TEST_BACKEND=winit SDL_VIDEODRIVER=x11 SDL_VIDEO_DRIVER=x11
export LD_LIBRARY_PATH="/tmp/integration-flight-hx/.haxelib/lime/8,3,2/templates/bin/hl/Linux64:$LD_LIBRARY_PATH"
record() {
  local stage=$1 code=0
  shift
  "$@" > "$p/logs/lime-input-winit-hl-$stage.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$p/logs/lime-input-winit-hl-$stage.exit"
  return "$code"
}
cd "$project"
for stage in build run; do
  for extension in log exit; do
    mv "$p/logs/lime-input-winit-hl-$stage.$extension" "$p/logs/lime-input-winit-hl-env-only-$stage.$extension"
  done
done
record build timeout 3600 haxelib run lime build linux -hl -release -Dtravis --haxedef=openfl_flight_winit
grep -Fx -- '-D openfl_flight_winit=1' "$project/bin/hl/haxe/release.hxml" > "$p/logs/input-winit-define.txt"
record run timeout 900 xvfb-run -a "$project/bin/hl/bin/TestMain"
