#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$p/../.." && pwd)
mount --bind "$p" /tmp/quimby-9b5c1521
p=/tmp/quimby-9b5c1521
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
export HXCPP_COMPILE_CACHE="$p/unit-hxcpp-cache" HXCPP_COMPILE_THREADS=3 FLIGHTHOST_NATIVE_JOBS=4
export FLIGHTHOST_NATIVE_CACHE="$p/toolkit-cache"
unset WAYLAND_DISPLAY WAYLAND_SOCKET
lane=$1
group=$2
label=$group-$lane
project="$p/unit-$label"
mkdir -p "$project" "$p/tmp-unit-$label"
export TMPDIR="$p/tmp-unit-$label"
case "$group" in
  focused) selected='^(system\.Display|app\.ApplicationBackground|ui\.(Window|WindowDisplay|WindowEvent|WindowState))Test$' ;;
  regression) selected='^(app|system|ui)\.' ;;
  regression-available) selected='^(?!(?:app\.FrameLoopTest|system\.ClipboardFormatTest|system\.GeolocationTest|system\.ResourceLeakTest|system\.SecureStorageTest|system\.StorageVolumeTest|ui\.DesktopMisuseTest|ui\.DragDropTest|ui\.GamepadTest|ui\.InputEventTest|ui\.MenuOpenCloseTest|ui\.MenuTest|ui\.PlatformFallbackTest|ui\.ScreenKeyboardTest|ui\.TrayIconTest|ui\.WebViewTest)$)(app|system|ui)\.' ;;
esac
record() {
  local name=$1 code=0
  shift
  "$@" > "$p/logs/unit-$label-$name.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$p/logs/unit-$label-$name.exit"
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
register flight "$FLIGHT_DESKTOP_PACKAGE"
flags=()
if [[ "$lane" == hl ]]; then flags=(-hl); target=hl; else target=linux; fi
record build timeout 1500 haxelib run lime build linux "${flags[@]}" -release -Dtravis
record run timeout 900 xvfb-run -a "$project/bin/$target/bin/TestMain"
