#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/../.."
p="$PWD/build-cache/proof-b9"
pushd "$BQ_REPO" > /dev/null
. build/quimby-flight-08/gate-env.sh
popd > /dev/null
export TMPDIR="$p/tmp" FLIGHT_HX_ROOT="$p/Flight-hx" LIME_TOOLS_SUPPORT=/tmp/integration-flight-hx/.haxelib/lime/8,3,2/src
export npm_config_cache="$p/npm-cache" npm_config_offline=true HXCPP_COMPILE_CACHE="$p/hxcpp-cache-samples"
export HXCPP_COMPILE_THREADS=4
unset HAXELIB_PATH HAXE_COMMAND
registry="$PWD/test/openfl-samples/.haxelib"
for spec in "lime=$PWD/lime" "openfl=$PWD/openfl" "flighthost=$PWD/host" "flight=$2" "hxcpp=$HXCPP_HAXELIB" "hxp=$p/sample-libs/hxp" "format=$p/sample-libs/format/release"; do
 name=${spec%%=*}
 directory=${spec#*=}
 test -r "$directory/haxelib.json"
 mkdir -p "$registry/$name"
 printf '%s\n' "$directory" > "$registry/$name/.dev"
done
bash test/conformance.sh "$1"
