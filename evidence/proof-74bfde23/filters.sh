#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$p/../.." && pwd)
mount --bind "$p" /tmp/quimby-74bfde23
p=/tmp/quimby-74bfde23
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
out="$p/native-filters/$target"
code=0
flags="$p/filters.hxml"
node host/scripts/build-flight-app.mjs "$target" "$FLIGHT_DESKTOP_PACKAGE" test/harness/src harness.Main "$out" test/fixtures "$flags" > "$p/logs/native-filters-$target-build.log" 2>&1 || code=$?
printf '%s\n' "$code" > "$p/logs/native-filters-$target-build.exit"
test "$code" = 0
export LD_LIBRARY_PATH="$out:$LD_LIBRARY_PATH"
args=(stdbuf -oL "$out/Main")
if [[ "$target" == hl ]]; then args=("$FLIGHT_HL_RUNTIME" "$out/app.hl"); fi
for backend in sdl; do
 mkdir -p "$p/native-filters-storage/$target-$backend"
 code=0
 OPENFL_FLIGHT_TEST_BACKEND="$backend" XDG_DATA_HOME="$p/native-filters-storage/$target-$backend" \
  timeout 240 xvfb-run -a "${args[@]}" > "$p/logs/native-filters-$target-$backend.log" 2>&1 || code=$?
 printf '%s\n' "$code" > "$p/logs/native-filters-$target-$backend.exit"
done
