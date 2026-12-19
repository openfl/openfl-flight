#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$p/../.." && pwd)
mount --bind "$p" /tmp/quimby-95044331
p=/tmp/quimby-95044331
cd "$root"
. build/quimby-flight-08/gate-env.sh
prior="$root/build-cache/proof-layout/product/build-cache/proof-layout"
export FLIGHT_DESKTOP_PACKAGE="$p/desktop-sdk" FLIGHT_DESKTOP_HAXELIB="$p/desktop-sdk"
export TMPDIR="$p/probe-tmp" HXCPP_COMPILE_CACHE="$prior/hxcpp-cache-samples" HXCPP_COMPILE_THREADS=4
export LIBGL_ALWAYS_SOFTWARE=1 XDG_SESSION_TYPE=x11 SDL_AUDIODRIVER=dummy SDL_AUDIO_DRIVER=dummy
export HAXELIB_PATH="$p/registry"
out="$p/out"
mkdir -p "$TMPDIR" "$out"
cd "$p/product"
register() {
  mkdir -p "$HAXELIB_PATH/$1"
  printf '%s\n' "$2" > "$HAXELIB_PATH/$1/.dev"
}
register hxcpp "$HXCPP_HAXELIB"
register flight "$FLIGHT_DESKTOP_PACKAGE"
register lime "$PWD/lime"
register openfl "$PWD/openfl"
register flighthost "$PWD/host"
printf 'Check\tExit\n' > "$p/results.tsv"
failed=0
record() {
  local name="$1" code=0
  shift
  "$@" > "$p/logs/$name.log" 2>&1 || code=$?
  printf '%s\t%s\n' "$name" "$code" >> "$p/results.tsv"
  if (( code != 0 )); then failed=1; fi
  return "$code"
}
if record bitmap-hl-build node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeBitmapOperationsSmoke "$out/bitmap-operations/hl"; then
  record bitmap-hl env LD_LIBRARY_PATH="$out/bitmap-operations/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" "${FLIGHT_HL_RUNTIME:-hl}" "$out/bitmap-operations/hl/app.hl" || :
fi
if record bitmap-cpp-build node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeBitmapOperationsSmoke "$out/bitmap-operations/cpp"; then
  record bitmap-cpp "$out/bitmap-operations/cpp/NativeBitmapOperationsSmoke" || :
fi
hl_built=0
cpp_built=0
record stage-hl-build node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/flight-app PublicDesktopStageProbe "$out/public-stage-native/hl" && hl_built=1
record stage-cpp-build node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/flight-app PublicDesktopStageProbe "$out/public-stage-native/cpp" && cpp_built=1
for backend in sdl winit; do
  if (( hl_built )); then
    record "stage-$backend-hl" env OPENFL_FLIGHT_TEST_PUBLIC_STAGE=1 OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/public-stage-native/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
      xvfb-run -a test/display-smoke/check-native.sh "${FLIGHT_HL_RUNTIME:-hl}" "$out/public-stage-native/hl/app.hl" "$PWD/openfl/assets/fonts/NotoSans-Regular.ttf" || :
  fi
  if (( cpp_built )); then
    record "stage-$backend-cpp" env OPENFL_FLIGHT_TEST_PUBLIC_STAGE=1 OPENFL_FLIGHT_TEST_BACKEND="$backend" \
      xvfb-run -a test/display-smoke/check-native.sh "$out/public-stage-native/cpp/PublicDesktopStageProbe" "$PWD/openfl/assets/fonts/NotoSans-Regular.ttf" || :
  fi
done
exit "$failed"
