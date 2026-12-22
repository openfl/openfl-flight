#!/usr/bin/env bash
set -eo pipefail
. "$(dirname "$0")/env.sh"
export HAXELIB_PATH="$p/filewatcher-registry"
mkdir -p "$HAXELIB_PATH/hxcpp"
printf '%s\n' "$HXCPP_HAXELIB" > "$HAXELIB_PATH/hxcpp/.dev"
output="$p/filewatcher-replay"
cd "$p/product"
sh test/harness/probes/run-lime-filewatcher-probe.sh "$output"
