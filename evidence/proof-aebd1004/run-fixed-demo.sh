#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
cd "$p/../.."
base="$PWD"
prior="$base/build-cache/proof-layout/product/build-cache/proof-layout"
pins="$base/../flight-08-wrap-evidence/pins"
. build/quimby-flight-08/gate-env.sh
mode=$1 target=$2 runtime=$3 shard=${4:-}
export FLIGHT_HX_ROOT="$prior/Flight-hx"
export LIME_TOOLS_SUPPORT=/tmp/integration-flight-hx/.haxelib/lime/8,3,2/src
export FLIGHT_DESKTOP_HAXELIB="$base/build-cache/haxeflixel-layout/desktop-sdk"
export CHROMIUM="$p/followup-product/test/harness/chromium-flight.sh" CHROMIUM_BINARY=/tmp/integration-chromium
export npm_config_cache="$prior/npm-cache" npm_config_offline=true
export HXCPP_COMPILE_THREADS=2
unset HAXELIB_PATH HAXEFLIXEL_DEMO HAXEFLIXEL_LINUX_HOST HAXEFLIXEL_LINUX_RUNTIME HAXEFLIXEL_CANDIDATE
if [[ $mode == stock-openfl ]]; then export HAXEFLIXEL_CANDIDATE=stock-openfl; fi
if [[ $target == linux ]]; then export HAXEFLIXEL_LINUX_RUNTIME="$runtime"; fi
label="$mode-$runtime${shard:+-$shard}"
if [[ -n $shard ]]; then
 export HAXEFLIXEL_DEMO="$(cat "$p/$shard-demos.txt")"
 export HXCPP_COMPILE_CACHE="$p/hxcpp-cache-$mode-$shard"
fi
exec 9>"$p/$label.lock"
flock 9
if test -s "$p/$label.exit"; then exit 0; fi
export TMPDIR="/tmp/quimby-aebd1004/tmp-$label"
mkdir -p "$TMPDIR"
cd /tmp/quimby-aebd1004
for dir in / /tmp "$PWD"; do test ! -e "${dir%/}/.haxelib"; done
code=0
xvfb-run -a node "$p/followup-product/scripts/check-haxeflixel.mjs"  "$pins/haxeflixel.tar.gz" "$pins/haxeflixel-demos.tar.gz"  "$pins/lime-8.4.0-rc.1-haxelib.zip" "$base/../lime-reference-work.6RgGPL/openfl"  "$FLIGHT_HX_ROOT" "$PWD/$label" "$target" --expanded > "$p/$label.log" 2>&1 || code=$?
printf '%s\n' "$code" > "$p/$label.exit"
