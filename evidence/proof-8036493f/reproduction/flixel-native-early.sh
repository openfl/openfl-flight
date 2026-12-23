#!/usr/bin/env bash
set -eo pipefail
. "$(dirname "$0")/env.sh"
pins="$agent/flight-08-wrap-evidence/pins"
mkdir -p "$p/flixel-runs"
cd "$p/flixel-runs"
unset HAXELIB_PATH HAXEFLIXEL_DEMO HAXEFLIXEL_LINUX_HOST HAXEFLIXEL_LINUX_RUNTIME
# Stock Lime's executable must resolve its bundled libhl through $ORIGIN.
IFS=: read -ra library_directories <<< "$LD_LIBRARY_PATH"
native_library_path=()
for directory in "${library_directories[@]}"; do
  if [[ -n "$directory" && ! -e "$directory/libhl.so" ]]; then
    native_library_path+=("$directory")
  fi
done
export LD_LIBRARY_PATH
LD_LIBRARY_PATH=$(IFS=:; printf '%s' "${native_library_path[*]}")
mode=${1:-openfl-flight}
label="flixel-linux-$mode"
code=0
HAXEFLIXEL_CANDIDATE="$mode" xvfb-run -a node "$p/product/scripts/check-haxeflixel.mjs" \
  "$pins/haxeflixel.tar.gz" "$pins/haxeflixel-demos.tar.gz" "$pins/lime-8.4.0-rc.1-haxelib.zip" \
  "$agent/lime-reference-work.6RgGPL/openfl" "$FLIGHT_HX_ROOT" "$PWD/linux-$mode" linux --expanded \
  > "$p/logs/$label.log" 2>&1 || code=$?
printf '%s\n' "$code" > "$p/logs/$label.exit"
