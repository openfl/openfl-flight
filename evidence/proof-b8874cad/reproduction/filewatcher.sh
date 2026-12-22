#!/usr/bin/env bash
set -eo pipefail
. "$(dirname "$0")/env.sh"
cd "$p/product"
export HAXELIB_PATH="$p/filewatcher-registry"
mkdir -p "$HAXELIB_PATH/hxcpp"
printf '%s\n' "$HXCPP_HAXELIB" > "$HAXELIB_PATH/hxcpp/.dev"
sh test/harness/probes/run-lime-filewatcher-probe.sh "$p/filewatcher"
