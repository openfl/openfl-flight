#!/usr/bin/env bash
set -eo pipefail
real=$(cd "$(dirname "$0")" && pwd)
export QUIMBY_AGENT_ROOT=$(cd "$real/../.." && pwd)
export QUIMBY_REPIN_PATH=/tmp/quimby-repin-55de74cd
mount --bind "$real" "$QUIMBY_REPIN_PATH"
. "$real/env.sh"
export TMPDIR="$p/tmp-native-retry"
export HAXELIB_PATH="$p/gate-registry"
mkdir -p "$TMPDIR"
pins="$agent/flight-08-wrap-evidence/pins"
product="$p/product"
cd "$product"
record() {
  local label=$1 code=0
  shift
  "$@" > "$p/logs/$label.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$p/logs/$label.exit"
  return "$code"
}
for backend in sdl winit; do
  for lane in hl cpp; do
    route="flight-$backend-$lane"
    record "retry-nativewindow-$backend-$lane" xvfb-run -a python3 test/harness/openfl-suite/run.py 9.6.0-dev "$route" \
      "$p/retry-nativewindow-$backend-$lane" nativewindow \
      --lime83 /tmp/integration-flight-hx/.haxelib/lime/8,3,2 --utest-archive "$pins/utest-1.13.2.zip" \
      --library "hxp=$pins/hxp.zip" --library "format=$pins/format.zip" --library "hxcpp=$HXCPP_HAXELIB" \
      --flight-sdk "$FLIGHT_DESKTOP_PACKAGE" --flight-hx "$FLIGHT_HX_ROOT" --build-timeout 3600 || :
  done
done
printf '%s\n' '-cp lime/src' '-D lime_flight' '-D borrow_openfl_window' > "$p/mouse-lock.hxml"
mouse_runner=test/display-smoke/check-native-lime-mouse-lock.sh
if ! command -v xwininfo >/dev/null; then mouse_runner="$p/mouse-lock-xdotool.sh"; fi
for probe in NativeStage3DWgpuResourcesProbe LimeMouseLockProbe; do
  for lane in cpp; do
    out="$p/retry-native-$probe-$lane"
    if [[ "$probe" == LimeMouseLockProbe ]]; then
      source_dir=test/flight-app
      flags="$p/mouse-lock.hxml"
    else
      source_dir=test/display-smoke/src
      flags="$p/stage3d-preview.hxml"
    fi
    record "retry-$probe-$lane-build" timeout 3600 node host/scripts/build-flight-app.mjs "$lane" "$FLIGHT_DESKTOP_PACKAGE" \
      "$source_dir" "$probe" "$out" '' "$flags" || continue
    if [[ "$lane" == hl ]]; then
      command=("$FLIGHT_HL_RUNTIME" "$out/app.hl")
    else
      command=("$out/$probe")
    fi
    for backend in sdl winit; do
      export OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out:$LD_LIBRARY_PATH"
      if [[ "$probe" == LimeMouseLockProbe ]]; then
        for mode in plain focus; do
          args=()
          if [[ "$mode" == focus ]]; then
            if ! command -v xmessage >/dev/null; then
              printf '%s\n' 'Focus-change variant requires xmessage, which is absent.' > "$p/logs/$probe-$lane-$backend-$mode.log"
              continue
            fi
            args=(--focus-change)
          fi
          record "retry-$probe-$lane-$backend-$mode" timeout 90 xvfb-run -a \
            sh "$mouse_runner" "${args[@]}" "${command[@]}" || :
        done
      else
        mkdir -p "$out/$backend"
        record "retry-$probe-$lane-$backend" timeout 180 xvfb-run -a "${command[@]}" "$out/$backend" || :
      fi
    done
  done
done
