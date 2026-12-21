#!/usr/bin/env bash
set -eo pipefail
. "$(dirname "$0")/env.sh"
export LC_ALL=C.UTF-8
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
run() {
  local label=$1 lane=$2 backend=$3 out="$p/mouse-$2"
  local -a cmd
  if [[ "$lane" == hl ]]; then cmd=("$FLIGHT_HL_RUNTIME" "$out/app.hl"); else cmd=("$out/LimeMouseLockProbe"); fi
  record "$label" env QUIMBY_MOUSE_CLICK="${QUIMBY_MOUSE_CLICK:-0}" OPENFL_FLIGHT_TEST_BACKEND="$backend" "LD_LIBRARY_PATH=$out:$LD_LIBRARY_PATH" \
    timeout 120 xvfb-run -a sh -x "$p/mouse-lock-xdotool.sh" "${cmd[@]}"
}
for lane in cpp hl; do
  out="$p/mouse-$lane"
  record "mouse-$lane-build" timeout 3600 node host/scripts/build-flight-app.mjs "$lane" "$FLIGHT_DESKTOP_PACKAGE" \
    test/flight-app LimeMouseLockProbe "$out" '' "$p/mouse.hxml" || continue
  if [[ "$lane" == cpp ]]; then QUIMBY_MOUSE_CLICK=1 run mouse-cpp-sdl-utf8 cpp sdl || :; fi
  for backend in sdl winit; do
    run "mouse-$lane-$backend" "$lane" "$backend" || :
  done
done
