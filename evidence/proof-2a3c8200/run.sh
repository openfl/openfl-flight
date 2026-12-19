#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$p/../.." && pwd)
mount --bind "$p" /tmp/quimby-2a3c8200
p=/tmp/quimby-2a3c8200
cd "$root"
. build/quimby-flight-08/gate-env.sh
prior="$root/build-cache/proof-layout/product/build-cache/proof-layout"
unit="$root/build-cache/proof-4dadb6ed/lime-unit"
export FLIGHT_HX_ROOT="$prior/Flight-hx" FLIGHT_DESKTOP_PACKAGE="$root/build-cache/proof-d754c732/desktop-sdk" FLIGHT_DESKTOP_HAXELIB="$root/build-cache/proof-d754c732/desktop-sdk"
export LIME_TOOLS_SUPPORT=/tmp/integration-flight-hx/.haxelib/lime/8,3,2/src
export SDL_AUDIODRIVER=dummy SDL_AUDIO_DRIVER=dummy SDL_VIDEODRIVER=x11 SDL_VIDEO_DRIVER=x11 LIBGL_ALWAYS_SOFTWARE=1
export LD_LIBRARY_PATH="$unit/native-libs:/tmp/integration-flight-hx/.haxelib/lime/8,3,2/templates/bin/hl/Linux64:$LD_LIBRARY_PATH"
export npm_config_cache="$prior/npm-cache" npm_config_offline=true
export UNIT_DEPENDENCIES="$unit/deps"
unset WAYLAND_DISPLAY WAYLAND_SOCKET
python3 -u "$p/run.py" > "$p/progress.log" 2>&1
