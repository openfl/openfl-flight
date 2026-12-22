#!/usr/bin/env bash
set -eo pipefail
. "$(dirname "$0")/env.sh"
cd "$p/product"
export HAXELIB_PATH="$p/compile-registry"
sh test/harness/probes/run-lime-filewatcher-probe.sh "$p/filewatcher"
