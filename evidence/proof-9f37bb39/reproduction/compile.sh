#!/usr/bin/env bash
set -eo pipefail
. "$(dirname "$0")/env.sh"
cd "$p/product"
export HAXELIB_PATH="$p/compile-registry"
mkdir -p "$HAXELIB_PATH"
record() {
  local label=$1 code=0
  shift
  "$@" > "$p/logs/$label.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$p/logs/$label.exit"
  return "$code"
}
record lime-8.3.2-api-hl node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/flight-app Lime832Compile   "$p/compile/lime-8.3.2-api" "" test/flight-app/lime-8.3.2-api.hxml || :
for mode in 8.3.2:Lime832Compile 8.4:Lime84Compile; do
  for lane in "" -stock; do
    label="lime-${mode%%:*}-api-web$lane"
    record "$label" node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app "${mode#*:}"       "$p/compile/$label" "" "test/flight-app/$label.hxml" || :
  done
done
