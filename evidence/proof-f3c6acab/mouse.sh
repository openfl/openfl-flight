#!/usr/bin/env bash
set -eo pipefail
. "$(dirname "$0")/env.sh"
export LC_ALL=C
command -v xdotool
export HAXELIB_PATH="$p/gate-registry"
cd "$p/product"
printf '%s\n' '-cp lime/src' '-D lime_flight' '-D borrow_openfl_window' > "$p/mouse.hxml"
record() {
  local label=$1 code=0
  shift
  "$@" > "$p/logs/$label.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$p/logs/$label.exit"
  return "$code"
}
for lane in hl cpp; do
  out="$p/mouse-$lane"
  record "mouse-$lane-build" timeout 3600 node host/scripts/build-flight-app.mjs "$lane" "$FLIGHT_DESKTOP_PACKAGE" \
    test/flight-app LimeMouseLockProbe "$out" '' "$p/mouse.hxml" || continue
  if [[ "$lane" == hl ]]; then cmd=("$FLIGHT_HL_RUNTIME" "$out/app.hl"); else cmd=("$out/LimeMouseLockProbe"); fi
  for backend in sdl winit; do
    record "mouse-$lane-$backend" env OPENFL_FLIGHT_TEST_BACKEND="$backend" "LD_LIBRARY_PATH=$out:$LD_LIBRARY_PATH" \
      timeout 120 xvfb-run -a sh "$p/mouse-lock-xdotool.sh" "${cmd[@]}" || :
  done
done
