#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$p/../.." && pwd)
mount --bind "$p" /tmp/quimby-5357b898
p=/tmp/quimby-5357b898
cd "$root"
. build/quimby-flight-08/gate-env.sh
prior="$root/build-cache/proof-layout/product/build-cache/proof-layout"
unit="$root/build-cache/proof-4dadb6ed/lime-unit"
suite="$p/product/test/harness/lime"
export FLIGHT_HX_ROOT="$prior/Flight-hx" FLIGHT_WEB_PACKAGE="$prior/Flight-hx"
export FLIGHT_DESKTOP_PACKAGE="$p/desktop-sdk" FLIGHT_DESKTOP_HAXELIB="$p/desktop-sdk"
export LIME_TOOLS_SUPPORT=/tmp/integration-flight-hx/.haxelib/lime/8,3,2/src
export LIBGL_ALWAYS_SOFTWARE=1 SDL_AUDIODRIVER=dummy SDL_AUDIO_DRIVER=dummy SDL_VIDEODRIVER=x11 SDL_VIDEO_DRIVER=x11
export LD_LIBRARY_PATH="$unit/native-libs:/tmp/integration-flight-hx/.haxelib/lime/8,3,2/templates/bin/hl/Linux64:$LD_LIBRARY_PATH"
export CHROMIUM="$p/product/test/harness/chromium-flight.sh" CHROMIUM_BINARY=/tmp/integration-chromium
export HXCPP_COMPILE_CACHE="$prior/hxcpp-cache-samples" HXCPP_COMPILE_THREADS=4
export FLIGHTHOST_NATIVE_CACHE="$p/toolkit-cache"
unset WAYLAND_DISPLAY WAYLAND_SOCKET
lane=$1
project="$p/image-$lane"
mkdir -p "$project" "$p/tmp-image-$lane"
export TMPDIR="$p/tmp-image-$lane"
if [[ "$lane" == cpp ]]; then
  selected='^graphics\.(ImageDecodeOutputTest|ImageEncodeOutputTest|ImageDecodeBufferTest|ImageCodecTest|ImageOperationOutputTest)$'
  sdk="$FLIGHT_DESKTOP_PACKAGE"
else
  selected='^graphics\.ImagePixelTest$'
  sdk="$FLIGHT_WEB_PACKAGE"
fi
record() {
  local label=$1 code=0
  shift
  "$@" > "$p/logs/image-$lane-$label.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$p/logs/image-$lane-$label.exit"
  return "$code"
}
record prepare python3 "$suite/check-unit.py" prepare "$project" --classes "$selected"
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
register flight "$sdk"
if [[ "$lane" == cpp ]]; then
  record build timeout 900 haxelib run lime build linux -release -Dtravis
  record run timeout 240 xvfb-run -a "$project/bin/linux/bin/TestMain"
else
  record build timeout 300 haxelib run lime build html5 -Dtravis
  html=$(find "$project/bin" -type f -name index.html -print -quit)
  test -n "$html"
  python3 -u -m http.server 0 --bind 127.0.0.1 --directory "$(dirname "$html")" > "$p/logs/image-$lane-server.log" 2>&1 &
  server=$!
  trap 'kill "$server" 2>/dev/null || true' EXIT
  for attempt in {1..40}; do
    port=$(sed -n 's/.* port \([0-9][0-9]*\) .*/\1/p' "$p/logs/image-$lane-server.log" | head -1)
    if [[ -n $port ]]; then break; fi
    sleep .1
  done
  record run xvfb-run -a node "$suite/run-unit-chromium.mjs" "http://127.0.0.1:$port/index.html" 240
fi
