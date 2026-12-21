#!/usr/bin/env bash
set -eo pipefail
. "$(dirname "$0")/env.sh"
export HAXELIB_PATH="$p/gate-registry" OPENFL_FLIGHT_TEST_BACKEND=sdl
cd "$p/product"
record() {
  local label=$1 code=0
  shift
  "$@" > "$p/logs/$label.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$p/logs/$label.exit"
  return "$code"
}
for probe in LimeFontGlyphProbe LimeHarfBuzzFontProbe LimeCairoFontSmoke; do
  source_dir=test/harness/probes
  if [[ "$probe" == LimeCairoFontSmoke ]]; then source_dir=test/flight-app; fi
  flags="$p/$probe.hxml"
  printf '%s\n' '-cp lime/src' '-D lime=8.3.2' '-D lime_flight' '-D lime_cffi' '-D lime_harfbuzz' '-D lime_cairo' > "$flags"
  if [[ "$probe" == LimeHarfBuzzFontProbe ]]; then
    printf '%s\n' '-resource openfl/assets/fonts/NotoSerif-Regular.ttf@harfbuzz-font' >> "$flags"
  fi
  for lane in hl cpp; do
    out="$p/$probe-$lane"
    record "$probe-$lane-build" timeout 3600 node host/scripts/build-flight-app.mjs "$lane" "$FLIGHT_DESKTOP_PACKAGE" \
      "$source_dir" "$probe" "$out" '' "$flags" || continue
    if [[ "$lane" == hl ]]; then cmd=("$FLIGHT_HL_RUNTIME" "$out/app.hl"); else cmd=("$out/$probe"); fi
    args=()
    if [[ "$probe" == LimeFontGlyphProbe ]]; then args=(openfl/assets/fonts/NotoSans-Regular.ttf); fi
    record "$probe-$lane-run" env "LD_LIBRARY_PATH=$out:$LD_LIBRARY_PATH" timeout 120 xvfb-run -a "${cmd[@]}" "${args[@]}" || :
  done
done
