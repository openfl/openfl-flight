#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$p/../.." && pwd)
mount --bind "$p" /tmp/quimby-aebd1004
p=/tmp/quimby-aebd1004
cd "$root"
. build/quimby-flight-08/gate-env.sh
cd "$p/final-fixture-product"
export LIBGL_ALWAYS_SOFTWARE=1 XDG_SESSION_TYPE=x11 SDL_AUDIODRIVER=dummy SDL_AUDIO_DRIVER=dummy
for target in hl cpp; do
 out="$p/native-9660484b/$target"
 args=("$out/Main")
 if [[ "$target" == hl ]]; then args=("$FLIGHT_HL_RUNTIME" "$out/app.hl"); fi
 code=0
 OPENFL_FLIGHT_TEST_BACKEND=sdl XDG_DATA_HOME="$p/native-9660484b-storage/$target-sdl" LD_LIBRARY_PATH="$out:$LD_LIBRARY_PATH" \
  timeout 120 xvfb-run -a "${args[@]}" > "$p/logs/native-b789ac59-$target-sdl.log" 2>&1 || code=$?
 printf '%s\n' "$code" > "$p/logs/native-b789ac59-$target-sdl.exit"
done
