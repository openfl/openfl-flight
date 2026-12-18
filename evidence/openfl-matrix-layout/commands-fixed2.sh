#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
cd "$p/../.."
prior="$PWD/build-cache/proof-layout/product/build-cache/proof-layout"
. build/quimby-flight-08/gate-env.sh
export TMPDIR="$p/tmp" HXCPP_COMPILE_CACHE="$prior/hxcpp-cache-samples"
export LIME_TOOLS_SUPPORT=/tmp/integration-flight-hx/.haxelib/lime/8,3,2/src
unset HAXELIB_PATH HAXE_COMMAND
cd "$p/product"
for target in linux hl; do
 (
  code=0
  xvfb-run -a sh test/flight-app/check-lime-cli-debug.sh "$prior/desktop-sdk" "$p/inputs/hxp" "$p/inputs/format/release" "$HXCPP_HAXELIB" "$target" > "$p/logs/lime-cli-debug-$target-fixed2.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$p/logs/lime-cli-debug-$target-fixed2.exit"
 ) &
done
wait
