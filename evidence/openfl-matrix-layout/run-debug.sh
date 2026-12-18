#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/../.."
s="$PWD/build-cache/proof-layout"
. build/quimby-flight-08/gate-env.sh
export LIME_TOOLS_SUPPORT=/tmp/integration-flight-hx/.haxelib/lime/8,3,2/src HXCPP_COMPILE_CACHE="$s/hxcpp-cache-samples" TMPDIR="$s/tmp"
export QUIMBY_REAL_HAXELIB="$(command -v haxelib)"
export PATH="$s/debug-tools:$PATH"
for route in linux hl; do
 cp "$s/lime-cli-debug-$route.log" "$s/lime-cli-debug-$route-standard.log"
 cp "$s/lime-cli-debug-$route.exit" "$s/lime-cli-debug-$route-standard.exit"
 : > "$s/lime-cli-debug-$route.exit"
 code=0
 xvfb-run -a sh test/flight-app/check-lime-cli-debug.sh "$s/desktop-sdk" "$s/sample-libs/hxp" "$s/sample-libs/format/release" "$HXCPP_HAXELIB" "$route" > "$s/lime-cli-debug-$route.log" 2>&1 || code=$?
 printf '%s\n' "$code" > "$s/lime-cli-debug-$route.exit"
done
