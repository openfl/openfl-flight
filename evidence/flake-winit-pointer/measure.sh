#!/usr/bin/env bash
set -euo pipefail
. "$(dirname "$0")/env.sh"
e="$agent/repo/evidence/flake-winit-pointer"
cd "$p/product"
export HAXELIB_PATH="$p/registry"
for lib in "hxcpp:$HXCPP_HAXELIB" "flight:$FLIGHT_DESKTOP_PACKAGE" "lime:$p/product/lime" "openfl:$p/product/openfl" "flighthost:$p/product/host"; do
  mkdir -p "$HAXELIB_PATH/${lib%%:*}"
  printf '%s\n' "${lib#*:}" > "$HAXELIB_PATH/${lib%%:*}/.dev"
done
out="$p/output"
node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeDesktopPointerSmoke "$out/pointer/hl" > "$e/build.log" 2>&1
sha256sum "$out/pointer/hl/app.hl" > "$e/app-sha256.txt"
printf 'Condition\tRun\tExit\tTail\n' > "$e/results.tsv"
load=()
cleanup() {
  if ((${#load[@]})); then kill "${load[@]}" 2>/dev/null || :; wait "${load[@]}" 2>/dev/null || :; fi
}
trap cleanup EXIT
for condition in baseline loaded; do
  count=20
  if [[ "$condition" == loaded ]]; then
    count=10
    for worker in 1 2 3 4; do yes >/dev/null & load+=("$!"); done
    ps -p "$(IFS=,; printf '%s' "${load[*]}")" -o pid,comm > "$e/load-workers.txt"
  fi
  for ((i=1;i<=count;i++)); do
    printf -v name '%s-%02d.log' "$condition" "$i"
    code=0
    OPENFL_FLIGHT_TEST_BACKEND=winit LD_LIBRARY_PATH="$out/pointer/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
      xvfb-run -a test/display-smoke/check-native.sh "${FLIGHT_HL_RUNTIME:-hl}" "$out/pointer/hl/app.hl" > "$p/$name" 2>&1 || code=$?
    tail -n 30 "$p/$name" > "$e/$name"
    printf '%s\t%d\t%d\t%s\n' "$condition" "$i" "$code" "$name" >> "$e/results.tsv"
  done
done
