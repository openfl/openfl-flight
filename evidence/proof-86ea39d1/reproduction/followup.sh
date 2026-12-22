#!/usr/bin/env bash
set -eo pipefail
. "$(dirname "$0")/env.sh"
cd "$p/product"
export HAXELIB_PATH="$p/browser-registry" CARGO_NET_OFFLINE=true
mkdir -p "$HAXELIB_PATH"
record() {
  local label=$1 code=0
  shift
  "$@" > "$p/logs/$label.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$p/logs/$label.exit"
  return "$code"
}
case "$1" in
  browser)
    for mode in 8.3.2:Lime832Compile 8.4:Lime84Compile; do
      for lane in "" -stock; do
        label="lime-${mode%%:*}-api-web$lane"
        record "$label" node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app           "${mode#*:}" "$p/browser/$label" "" "test/flight-app/$label.hxml" || :
      done
    done
    ;;
  sdk)
    unset CARGO_TARGET_DIR
    record sdk-build node scripts/build-flight-desktop.mjs "$FLIGHT_HX_ROOT" "$HASHLINK_INCLUDE" "$FLIGHT_DESKTOP_PACKAGE"
    ;;
esac
