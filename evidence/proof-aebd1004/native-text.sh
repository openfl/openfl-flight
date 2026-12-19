#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$p/../.." && pwd)
mount --bind "$p" /tmp/quimby-aebd1004
p=/tmp/quimby-aebd1004
cd "$root"
. build/quimby-flight-08/gate-env.sh
prior="$root/build-cache/proof-layout/product/build-cache/proof-layout"
export FLIGHT_HX_ROOT="$prior/Flight-hx" FLIGHT_DESKTOP_PACKAGE="$prior/desktop-sdk" FLIGHT_DESKTOP_HAXELIB="$prior/desktop-sdk"
export TMPDIR="$p/native-tmp" HXCPP_COMPILE_CACHE="$prior/hxcpp-cache-samples" HXCPP_COMPILE_THREADS=3
mkdir -p "$TMPDIR"
export LIBGL_ALWAYS_SOFTWARE=1 XDG_SESSION_TYPE=x11 SDL_AUDIODRIVER=dummy SDL_AUDIO_DRIVER=dummy
unset HAXEFLIB_PATH HAXELIB_PATH WAYLAND_DISPLAY WAYLAND_SOCKET SDL_VIDEO_FORCE_EGL SDL_VIDEO_X11_FORCE_EGL
cd "$p/product"
export HAXELIB_PATH="$p/native-registry"
mkdir -p "$HAXELIB_PATH/hxcpp"
printf "%s\n" "$HXCPP_HAXELIB" > "$HAXELIB_PATH/hxcpp/.dev"
target=$1
out="$p/native-text/$target"
record() {
 local name=$1 code=0
 shift
 "$@" > "$p/logs/$name.log" 2>&1 || code=$?
 printf '%s\n' "$code" > "$p/logs/$name.exit"
 return "$code"
}
record "native-text-$target-build" node host/scripts/build-flight-app.mjs "$target" "$FLIGHT_DESKTOP_PACKAGE" test/flight-app PublicDesktopTextProbe "$out"
export LD_LIBRARY_PATH="$out:$LD_LIBRARY_PATH"
args=("$out/PublicDesktopTextProbe")
if [[ "$target" == hl ]]; then args=("$FLIGHT_HL_RUNTIME" "$out/app.hl"); fi
for backend in sdl winit; do
 OPENFL_FLIGHT_TEST_BACKEND="$backend" record "native-text-$target-$backend" timeout 120 xvfb-run -a test/display-smoke/check-public-native-text.sh "$PWD/openfl/assets/fonts/NotoSerif-Regular.ttf" "${args[@]}" || true
done
