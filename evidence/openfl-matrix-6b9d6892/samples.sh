#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/../.."
p="$PWD/build-cache/proof-6b9d6892"
. build/quimby-flight-08/gate-env.sh
export PATH="/home/agent/.cargo/bin:$PATH" TMPDIR="$p/tmp" FLIGHT_HX_ROOT="$p/Flight-hx"
export LIME_TOOLS_SUPPORT=/tmp/integration-flight-hx/.haxelib/lime/8,3,2/src
export npm_config_cache="$p/npm-cache" npm_config_offline=false
export HXCPP_COMPILE_CACHE="$p/hxcpp-cache-samples"
flight=$2
registry="$PWD/test/openfl-samples/.haxelib"
for spec in "lime=$PWD/lime-flight" "openfl=$PWD" "flight=$flight" "hxcpp=$HXCPP_HAXELIB" \
             "hxp=$p/sample-libs/hxp" "format=$p/sample-libs/format/release"; do
  name=${spec%%=*}
  directory=${spec#*=}
  test -r "$directory/haxelib.json"
  mkdir -p "$registry/$name"
  printf '%s\n' "$directory" > "$registry/$name/.dev"
done
export QUIMBY_REAL_HAXELIB="$(command -v haxelib)"
export QUIMBY_SAMPLE_LOGS="$p/sample-build-logs"
export PATH="$p/sample-tools:$PATH"
bash test/conformance.sh "$1"
