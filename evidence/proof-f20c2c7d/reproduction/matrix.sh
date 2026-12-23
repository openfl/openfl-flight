#!/usr/bin/env bash
set -eo pipefail
. "$(dirname "$0")/env.sh"
export HAXELIB_PATH="$p/gate-registry"
cd "$p/product"
pins="$agent/flight-08-wrap-evidence/pins"
record() {
  local label=$1 code=0
  shift
  printf '%s %s start\n' "$(date -u +%FT%TZ)" "$label"
  "$@" > "$p/logs/$label.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$p/logs/$label.exit"
  printf '%s %s exit %s\n' "$(date -u +%FT%TZ)" "$label" "$code"
  return "$code"
}
native_probe() {
  local probe=$1 source=$2 lane=$3 flags=$4 label=${5:-$1}
  local out="$p/apps/$label-$lane"
  record "$label-$lane-build" timeout 3600 node host/scripts/build-flight-app.mjs "$lane" "$FLIGHT_DESKTOP_PACKAGE"     "$source" "$probe" "$out" '' "$flags" || return
  if [[ "$lane" == hl ]]; then command=("$FLIGHT_HL_RUNTIME" "$out/app.hl")
  else command=("$out/${probe##*.}"); fi
  runtime_path="$out:$LD_LIBRARY_PATH"
}
case "$1" in
  npm)
    if grep -Fq 'Clipboard did not observe the external replacement' "$p/gate-steps/172-L229.log"; then
      record clipboard-sdl-hl-replay env OPENFL_FLIGHT_TEST_BACKEND=sdl \
        LD_LIBRARY_PATH="$FLIGHT_GATE_OUT/public-clipboard-native/hl:$LD_LIBRARY_PATH" xvfb-run -a \
        test/display-smoke/check-public-clipboard.sh "$FLIGHT_HL_RUNTIME" "$FLIGHT_GATE_OUT/public-clipboard-native/hl/app.hl" || :
    fi
    out="$FLIGHT_GATE_OUT/npm"
    if [[ ! -f "$out/package.json" ]]; then
      record npm-build node scripts/npm/build.mjs "$FLIGHT_HX_ROOT" "$OPENFL_NPM_REFERENCE" "$out"
    fi
    record npm-public-api node scripts/check-public-api.mjs "$OPENFL_NPM_REFERENCE" "$p/npm-public-api-diff.txt" --npm-artifact "$out" || :
    record npm-smoke node scripts/npm/smoke.cjs "$out" || :
    record npm-stage3d xvfb-run -a node scripts/npm/check-stage3d.mjs "$out" || :
    if [[ ! -f "$out/dist/openfl.swc" ]]; then record npm-swc node scripts/npm/build-swc.mjs "$out" || :; fi
    record npm-royale xvfb-run -a node scripts/npm/check-royale.mjs "$out" || :
    record npm-royale-rest xvfb-run -a node scripts/npm/check-royale-rest.mjs "$out" || :
    record npm-pack npm pack --offline --pack-destination "$p" "$out" || :
    starling="$agent/repo/build/quimby-dec11/repin/review-as3-inputs/starling-v2.8.tar.gz"
    record as3-starling xvfb-run -a node scripts/npm/check-as3-samples.mjs "$OPENFL_AS3_SAMPLES"       "$OPENFL_AS3_GENERATOR" "$out" "$p/as3-starling" "--reference=$OPENFL_NPM_REFERENCE"       "--starling=$starling" --flash-aliases || :
    ;;
  flixel)
    mkdir -p "$p/flixel-runs"
    cd "$p/flixel-runs"
    unset HAXELIB_PATH HAXEFLIXEL_DEMO HAXEFLIXEL_LINUX_HOST HAXEFLIXEL_LINUX_RUNTIME HAXEFLIXEL_CANDIDATE
    for mode in stock-openfl openfl-flight; do
      (
        if [[ "$mode" == stock-openfl ]]; then export HAXEFLIXEL_CANDIDATE=stock-openfl; fi
        record "flixel-$mode" xvfb-run -a node "$p/product/scripts/check-haxeflixel.mjs"           "$pins/haxeflixel.tar.gz" "$pins/haxeflixel-demos.tar.gz" "$pins/lime-8.4.0-rc.1-haxelib.zip"           "$agent/lime-reference-work.6RgGPL/openfl" "$FLIGHT_HX_ROOT" "$PWD/$mode" html5 --expanded || :
      )
    done
    ;;
  native)
    for backend in sdl winit; do
      for lane in hl cpp; do
        record "nativewindow-$backend-$lane" xvfb-run -a python3 test/harness/openfl-suite/run.py           9.6.0-dev "flight-$backend-$lane" "$p/nativewindow-$backend-$lane" nativewindow           --lime83 /tmp/integration-flight-hx/.haxelib/lime/8,3,2 --utest-archive "$pins/utest-1.13.2.zip"           --library "hxp=$pins/hxp.zip" --library "format=$pins/format.zip" --library "hxcpp=$HXCPP_HAXELIB"           --flight-sdk "$FLIGHT_DESKTOP_PACKAGE" --flight-hx "$FLIGHT_HX_ROOT" --build-timeout 3600 || :
      done
    done
    for lane in hl cpp; do
      native_probe NativeStage3DWgpuResourcesProbe test/display-smoke/src "$lane" "$p/stage3d-preview.hxml" || continue
      for backend in sdl winit; do
        mkdir -p "$p/apps/stage3d-$lane-$backend-storage"
        record "stage3d-resources-$lane-$backend" env OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$runtime_path"           timeout 180 xvfb-run -a "${command[@]}" "$p/apps/stage3d-$lane-$backend-storage" || :
      done
    done
    for lane in hl cpp; do
      native_probe BitmapMaskCaptureProbe test/harness/probes "$lane" '' || continue
      record "bitmap-mask-$lane" env LD_LIBRARY_PATH="$runtime_path" timeout 180 xvfb-run -a "${command[@]}" || :
    done
    if record bitmap-mask-web-build node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE"       test/harness/probes BitmapMaskCaptureProbe "$p/apps/bitmap-mask-web"; then
      record bitmap-mask-web-run xvfb-run -a node test/flight-app/check-web.mjs "$p/apps/bitmap-mask-web" --bitmap-mask-capture || :
    fi
    printf '%s\n' '-D tools' '-D harness_compare' '-D harness_package=display' '-D HXCPP_CHECK_POINTER' '-D HXCPP_STACK_TRACE' > "$p/display-native.hxml"
    for lane in hl cpp; do
      native_probe harness.Main test/harness/src "$lane" "$p/display-native.hxml" || continue
      record "display-$lane" env LD_LIBRARY_PATH="$runtime_path" timeout 300 xvfb-run -a "${command[@]}" || :
    done
    ;;
  display-replay)
    native_probe harness.Main test/harness/src cpp "$p/display-native.hxml" display-replay || exit $?
    record display-cpp-replay env LD_LIBRARY_PATH="$runtime_path" timeout 300 xvfb-run -a "${command[@]}"
    ;;
  catalog-replay)
    native_probe harness.Main test/harness/src cpp "$p/catalog-native.hxml" catalog-replay || exit $?
    record catalog-cpp-replay env LD_LIBRARY_PATH="$runtime_path" timeout 600 xvfb-run -a "${command[@]}"
    ;;
  catalog)
    printf '%s\n' '-D tools' '-D harness_compare' '-D harness_package=all' '-D HXCPP_CHECK_POINTER' '-D HXCPP_STACK_TRACE' > "$p/catalog-native.hxml"
    for lane in hl cpp; do
      native_probe harness.Main test/harness/src "$lane" "$p/catalog-native.hxml" catalog || continue
      record "catalog-$lane" env LD_LIBRARY_PATH="$runtime_path" timeout 600 xvfb-run -a "${command[@]}" || :
    done
    record catalog-browser timeout 3600 xvfb-run -a node test/harness/run-js-esm.mjs \
      --flight-root "$FLIGHT_HX_ROOT" --out-dir "$p/catalog-browser" --package all --browser "$CHROMIUM" || :
    ;;
  scale9)
    export LC_ALL=C
    for entry in TriangleOverlap: GradientStroke:--gradient-strokes BitmapStroke:--bitmap-strokes ShaderFill:--shader-fills ShaderQuad:--shader-quads; do
      probe="StageScale9${entry%%:*}Probe"
      flags=()
      if [[ -n "${entry#*:}" ]]; then flags=("${entry#*:}"); fi
      for lane in hl cpp; do
        native_probe "$probe" test/flight-app "$lane" '' || continue
        for backend in sdl winit; do
          record "$probe-$lane-$backend" env OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$runtime_path"             timeout 60 xvfb-run -a sh test/display-smoke/check-native-scale9-triangles.sh "${flags[@]}" "${command[@]}" || :
        done
      done
    done
    ;;
  mouse)
    printf '%s\n' '-cp lime/src' '-D lime_flight' '-D borrow_openfl_window' > "$p/mouse.hxml"
    for lane in hl cpp; do
      native_probe LimeMouseLockProbe test/flight-app "$lane" "$p/mouse.hxml" || continue
      if [[ "$lane" == cpp ]]; then
        record mouse-cpp-sdl-utf8 env LC_ALL=C.UTF-8 OPENFL_FLIGHT_TEST_BACKEND=sdl LD_LIBRARY_PATH="$runtime_path"           timeout 30 xvfb-run -a sh -x "$p/mouse-lock-xdotool.sh" "${command[@]}" || :
      fi
      for backend in sdl winit; do
        record "mouse-$lane-$backend" env LC_ALL=C OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$runtime_path"           timeout 90 xvfb-run -a sh -x "$p/mouse-lock-xdotool.sh" "${command[@]}" || :
      done
    done
    printf '%s\n' '-cp lime/src' '-D lime_flight' '-D lime=8.4.0-rc.1' '-D lime_cffi' > "$p/drag.hxml"
    for lane in hl cpp; do
      native_probe LimeDragProbe test/flight-app "$lane" "$p/drag.hxml" || continue
      for backend in sdl winit; do
        record "drag-$lane-$backend" env LC_ALL=C OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$runtime_path"           timeout 120 xvfb-run -a sh -x test/display-smoke/check-native-lime-drag.sh "${command[@]}" || :
      done
    done
    ;;
esac
