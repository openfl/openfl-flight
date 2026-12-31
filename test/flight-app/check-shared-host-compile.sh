#!/bin/sh
# Type-checks all of the shared host layer (lime._internal.flight, openfl._internal.flight) and FlightRaw against a desktop SDK on HashLink and hxcpp.
# Both targets compile fully with every member kept, so C declarations are checked too. Usage: check-shared-host-compile.sh <flight desktop SDK>
set -eu
sdk=$1
repo=$(cd "$(dirname "$0")/../.." && pwd)
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
cd "$repo"
python3 scripts/generate-flight-c-externs.py "$sdk/generated/externs/flight" --check
node lime/tools/flight/build-flight-app.mjs hl "$sdk" test/flight-app/shared-host SharedHostCompileCheck "$out/hl" "" test/flight-app/shared-host/shared-host.hxml
node lime/tools/flight/build-flight-app.mjs cpp "$sdk" test/flight-app/shared-host SharedHostCompileCheck "$out/cpp" "" test/flight-app/shared-host/shared-host.hxml
# A display build is where FlightRaw and the FlightNative callers need the Flight C header on hxcpp.
node lime/tools/flight/build-flight-app.mjs cpp "$sdk" test/display-smoke/src NativeDisplayFrameSmoke "$out/display-cpp"
echo "PASS shared host code compiles on HashLink and hxcpp"
