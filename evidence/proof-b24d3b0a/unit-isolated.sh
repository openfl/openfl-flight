#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$p/../.." && pwd)
mount --bind "$p" /tmp/quimby-b24d3b0a
p=/tmp/quimby-b24d3b0a
cd "$root"
. build/quimby-flight-08/gate-env.sh
prior="$root/build-cache/proof-layout/product/build-cache/proof-layout"
unit="$root/build-cache/proof-4dadb6ed/lime-unit"
suite="$p/product/test/harness/lime"
export FLIGHT_HX_ROOT="$prior/Flight-hx" FLIGHT_WEB_PACKAGE="$prior/Flight-hx"
export FLIGHT_DESKTOP_PACKAGE="$root/build-cache/proof-586b9416/desktop-sdk" FLIGHT_DESKTOP_HAXELIB="$root/build-cache/proof-586b9416/desktop-sdk"
export LIME_TOOLS_SUPPORT=/tmp/integration-flight-hx/.haxelib/lime/8,3,2/src
export LIBGL_ALWAYS_SOFTWARE=1 SDL_AUDIODRIVER=dummy SDL_AUDIO_DRIVER=dummy SDL_VIDEODRIVER=x11 SDL_VIDEO_DRIVER=x11
export LD_LIBRARY_PATH="$unit/native-libs:/tmp/integration-flight-hx/.haxelib/lime/8,3,2/templates/bin/hl/Linux64:$LD_LIBRARY_PATH"
export CHROMIUM="$p/product/test/harness/chromium-flight.sh" CHROMIUM_BINARY=/tmp/integration-chromium
export HXCPP_COMPILE_CACHE="$prior/hxcpp-cache-samples" HXCPP_COMPILE_THREADS=4
export FLIGHTHOST_NATIVE_CACHE="$p/toolkit-cache"
unset WAYLAND_DISPLAY WAYLAND_SOCKET
lane=$1
group=$2
label=$group-$lane
project="$p/unit-$label"
mkdir -p "$project" "$p/tmp-unit-$label"
export TMPDIR="$p/tmp-unit-$label"
if [[ "$group" == cairo ]]; then
  selected='^(graphics\.Cairo[^.]*Test|text\.HarfBuzz(Buffer|Set)Test)$'
elif [[ "$group" == compositor ]]; then
  selected='^ui\.WindowCompositorTest$'
elif [[ "$group" == fullscreen ]]; then
  selected='^ui\.WindowFullscreenStateTest$'
elif [[ "$group" == order ]]; then
  selected='^ui\.WindowOrderTest$'
elif [[ "$group" == frame ]]; then
  selected='^app\.Frame(Options|SwapCollector)Test$'
else
  selected='^ui\.Window(FullscreenState|Order|Compositor)Test$'
fi
record() {
  local name=$1 code=0
  shift
  "$@" > "$p/logs/unit-$label-$name.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$p/logs/unit-$label-$name.exit"
  return "$code"
}
exclude=()
if [[ "$group" == order ]]; then exclude=(--exclude ui.WindowOrderTest.testWindowsAreStackedAsAsked); fi
record prepare python3 "$suite/check-unit.py" prepare "$project" --classes "$selected" "${exclude[@]}"
cd "$project"
export HAXELIB_PATH="$project/.haxelib"
register() {
  mkdir -p "$HAXELIB_PATH/$1"
  printf '%s\n' "$2" > "$HAXELIB_PATH/$1/.dev"
}
register utest "$suite/vendor/utest-1.13.2"
for name in hxp format; do
 manifest=$(find "$unit/deps/$name" -name haxelib.json -print -quit)
 register "$name" "$(dirname "$manifest")"
done
register hxcpp "$HXCPP_HAXELIB"
register lime "$p/product/lime"
register flighthost "$p/product/host"
register flight "$FLIGHT_DESKTOP_PACKAGE"
flags=()
if [[ "$lane" == hl ]]; then flags=(-hl); target=hl; else target=linux; fi
record build timeout 1500 haxelib run lime build linux "${flags[@]}" -release -Dtravis
record run timeout 260 xvfb-run -a "$project/bin/$target/bin/TestMain"
