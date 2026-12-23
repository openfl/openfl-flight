#!/usr/bin/env bash
set -eo pipefail
. "$(dirname "$0")/env.sh"
pins="$agent/flight-08-wrap-evidence/pins"
mkdir -p "$p/flixel-runs"
cd "$p/flixel-runs"
unset HAXELIB_PATH HAXEFLIXEL_DEMO HAXEFLIXEL_LINUX_HOST HAXEFLIXEL_LINUX_RUNTIME
for target in html5 linux; do
  for mode in stock-openfl openfl-flight; do
    label="flixel-$target-$mode"
    code=0
    HAXEFLIXEL_CANDIDATE="$mode" xvfb-run -a node "$p/product/scripts/check-haxeflixel.mjs" \
      "$pins/haxeflixel.tar.gz" "$pins/haxeflixel-demos.tar.gz" "$pins/lime-8.4.0-rc.1-haxelib.zip" \
      "$agent/lime-reference-work.6RgGPL/openfl" "$FLIGHT_HX_ROOT" "$PWD/$target-$mode" "$target" --expanded \
      > "$p/logs/$label.log" 2>&1 || code=$?
    printf '%s\n' "$code" > "$p/logs/$label.exit"
  done
done
