#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$p/../.."; pwd)
mount --bind "$p" /tmp/quimby-a76fc748
p=/tmp/quimby-a76fc748
cd "$root"
. build/quimby-flight-08/gate-env.sh
export LIBGL_ALWAYS_SOFTWARE=1 XDG_SESSION_TYPE=x11 SDL_AUDIODRIVER=dummy SDL_AUDIO_DRIVER=dummy
fixture="$p/product/test/harness/native-http-host.mjs"
for backend in sdl winit; do
  export OPENFL_FLIGHT_TEST_BACKEND="$backend"
  for runtime in hl cpp; do
    out="$p/cold/$runtime"
    if [[ "$runtime" == hl ]]; then
      launch=("${FLIGHT_HL_RUNTIME:-hl}" "$out/app.hl")
    else
      launch=("$out/NativeURLLoaderLoopback")
    fi
    code=0
    LD_LIBRARY_PATH="$out${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" node "$fixture" xvfb-run -a "${launch[@]}" > "$p/logs/cold-$backend-$runtime-loopback.log" 2>&1 || code=$?
    printf '%s\n' "$code" > "$p/logs/cold-$backend-$runtime-loopback.exit"
  done
done
