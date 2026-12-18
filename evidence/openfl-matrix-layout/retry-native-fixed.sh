#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
cd "$p/../.."
prior="$PWD/build-cache/proof-layout/product/build-cache/proof-layout"
. build/quimby-flight-08/gate-env.sh
export TMPDIR="$p/tmp" npm_config_cache="$prior/npm-cache" npm_config_offline=true
export FLIGHT_HX_ROOT="$prior/Flight-hx"
export LIME_TOOLS_SUPPORT=/tmp/integration-flight-hx/.haxelib/lime/8,3,2/src
export HXCPP_COMPILE_CACHE="$prior/hxcpp-cache-samples" HXCPP_COMPILE_THREADS=4
unset HAXE_COMMAND HAXELIB_PATH
mkdir -p "$TMPDIR" "$p/logs" "$p/product/test/openfl-samples"
cd "$p/product"
code=0
bash test/conformance.sh 'neko cpp' > "$p/logs/samples-native-fixed.log" 2>&1 || code=$?
printf '%s\n' "$code" > "$p/logs/samples-native-fixed.exit"
