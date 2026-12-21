#!/usr/bin/env bash
set -eo pipefail
. "$(dirname "$0")/env.sh"
lane=$1
group=$2
suite="$p/product/test/harness/lime"
pins="$agent/flight-08-wrap-evidence/pins"
project="$p/lime-$group-$lane"
for lib in hxp format; do
  mkdir -p "$p/deps/$lib"
  if [[ ! -e "$p/deps/$lib/.ready" ]]; then
    unzip -oq "$pins/$lib.zip" -d "$p/deps/$lib"
    touch "$p/deps/$lib/.ready"
  fi
done
select=$(cat "$p/$group-selector.txt")
record() {
  local stage=$1 code=0
  shift
  "$@" > "$p/logs/lime-$group-$lane-$stage.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$p/logs/lime-$group-$lane-$stage.exit"
  return "$code"
}
record prepare python3 "$suite/check-unit.py" prepare "$project" --classes "$select"
export HAXELIB_PATH="$project/.haxelib"
register() {
  mkdir -p "$HAXELIB_PATH/$1"
  printf '%s\n' "$2" > "$HAXELIB_PATH/$1/.dev"
}
register utest "$suite/vendor/utest-1.13.2"
for lib in hxp format; do
  manifest=$(find "$p/deps/$lib" -name haxelib.json -print -quit)
  test -f "$manifest"
  register "$lib" "$(dirname "$manifest")"
done
register hxcpp "$HXCPP_HAXELIB"
register lime "$p/product/lime"
register flighthost "$p/product/host"
register flight "$FLIGHT_DESKTOP_PACKAGE"
cd "$project"
export OPENFL_FLIGHT_TEST_BACKEND=sdl SDL_VIDEODRIVER=x11 SDL_VIDEO_DRIVER=x11
export LD_LIBRARY_PATH="/tmp/integration-flight-hx/.haxelib/lime/8,3,2/templates/bin/hl/Linux64:$LD_LIBRARY_PATH"
unset WAYLAND_DISPLAY WAYLAND_SOCKET
flags=()
if [[ "$lane" == hl ]]; then flags=(-hl); target=hl; else target=linux; fi
record build timeout 3600 haxelib run lime build linux "${flags[@]}" -release -Dtravis
record run timeout 900 xvfb-run -a "$project/bin/$target/bin/TestMain"
