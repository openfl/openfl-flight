#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$p/../.."; pwd)
mount --bind "$p" /tmp/quimby-a76fc748
p=/tmp/quimby-a76fc748
cd "$root"
. build/quimby-flight-08/gate-env.sh
export LIBGL_ALWAYS_SOFTWARE=1 XDG_SESSION_TYPE=x11 SDL_AUDIODRIVER=dummy SDL_AUDIO_DRIVER=dummy
stdlib=/tmp/integration-flight-hx/.haxelib/lime/8,3,2/templates/bin/hl/Linux64
out="$p/gate-final-out/url-loader-wire"
export LD_LIBRARY_PATH="$out/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}:$root/build-cache/proof-4dadb6ed/lime-unit/native-libs:$stdlib"
for backend in sdl winit; do
  code=0
  OPENFL_FLIGHT_TEST_BACKEND="$backend" xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/hl/app.hl" "$out" > "$p/logs/wire-hl-$backend-retry.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$p/logs/wire-hl-$backend-retry.exit"
done
