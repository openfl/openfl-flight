#!/usr/bin/env bash
set -eo pipefail
p=$(cd "$(dirname "$0")" && pwd)
agent=$(cd "$p/../.." && pwd)
run() {
  local label=$1 stage=$2 code=0
  shift 2
  unshare -Ur -m bash "$p/$stage.sh" "$@" > "$p/logs/$label-launch.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$p/logs/$label-launch.exit"
  return "$code"
}
run flixel matrix flixel || :
run browser followup browser || :
run sdk followup sdk
run lime-input-sdl-hl lime hl input-sdl sdl || :
run lime-input-winit-hl lime hl input-winit winit || :
run lime-input-sdl-cpp lime cpp input-sdl sdl || :
for lane in hl cpp; do run "lime-menu-$lane" lime "$lane" menu sdl || :; done
python3 "$p/collect.py"
