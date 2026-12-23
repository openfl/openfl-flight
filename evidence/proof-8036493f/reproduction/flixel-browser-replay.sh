#!/usr/bin/env bash
set -eo pipefail
. "$(dirname "$0")/env.sh"
pins="$agent/flight-08-wrap-evidence/pins"
mode=$1
demos=$2
attempt=${3:-replay}
label="flixel-html5-$mode-$attempt"
cd "$p/flixel-runs"
unset HAXELIB_PATH HAXEFLIXEL_LINUX_HOST HAXEFLIXEL_LINUX_RUNTIME
code=0
HAXEFLIXEL_DEMO="$demos" HAXEFLIXEL_CANDIDATE="$mode" xvfb-run -a node "$p/product/scripts/check-haxeflixel.mjs" \
  "$pins/haxeflixel.tar.gz" "$pins/haxeflixel-demos.tar.gz" "$pins/lime-8.4.0-rc.1-haxelib.zip" \
  "$agent/lime-reference-work.6RgGPL/openfl" "$FLIGHT_HX_ROOT" "$PWD/html5-$mode-$attempt" html5 --expanded \
  > "$p/logs/$label.log" 2>&1 || code=$?
printf '%s\n' "$code" > "$p/logs/$label.exit"
