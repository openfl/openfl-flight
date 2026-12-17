#!/bin/sh
# Type-checks all of shared/src/flighthost and FlightRaw against a desktop SDK on HashLink and hxcpp.
# hxcpp stops after Haxe generation. Usage: check-shared-host-compile.sh <flight desktop SDK>
set -eu
sdk=$1
repo=$(cd "$(dirname "$0")/../.." && pwd)
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
cd "$repo"
python3 scripts/generate-flight-c-externs.py "$sdk/generated/externs/flight" --check
node scripts/build-flight-app.mjs hl "$sdk" test/flight-app/shared-host SharedHostCompileCheck "$out/hl" "" test/flight-app/shared-host/shared-host.hxml
printf '%s\n' '-D no-compilation' > "$out/no-compilation.hxml"
cat test/flight-app/shared-host/shared-host.hxml >> "$out/no-compilation.hxml"
node scripts/build-flight-app.mjs cpp "$sdk" test/flight-app/shared-host SharedHostCompileCheck "$out/cpp" "" "$out/no-compilation.hxml"
echo "PASS shared host code compiles on HashLink and hxcpp"
