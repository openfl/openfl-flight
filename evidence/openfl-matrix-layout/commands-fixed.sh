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
tar --exclude=Export --exclude=export --exclude=.haxelib -C "$prior/../../test/openfl-samples" -cf - . |
  tar -C "$p/product/test/openfl-samples" -xf -
cd "$p/product"
registry="$PWD/test/openfl-samples/.haxelib"
register() {
 local name=$1 library=$2
 test -r "$library/haxelib.json"
 mkdir -p "$registry/$name"
 printf '%s\n' "$library" > "$registry/$name/.dev"
}
record() {
 local name=$1 code=0
 shift
 "$@" > "$p/logs/$name-fixed.log" 2>&1 || code=$?
 printf '%s\n' "$code" > "$p/logs/$name-fixed.exit"
}
(record npm-build node scripts/npm/build.mjs "$prior/Flight-hx" /tmp/integration-openfl-npm/reference "$p/npm-package") &
for target in linux hl; do
 (record "lime-cli-debug-$target" xvfb-run -a sh test/flight-app/check-lime-cli-debug.sh "$prior/desktop-sdk" "$prior/sample-libs/hxp" "$prior/sample-libs/format/release" "$HXCPP_HAXELIB" "$target") &
done
(
 register lime "$PWD/lime"
 register openfl "$PWD/openfl"
 register flighthost "$PWD/host"
 register hxp "$prior/sample-libs/hxp"
 register format "$prior/sample-libs/format/release"
 register hxcpp "$HXCPP_HAXELIB"
 register flight "$prior/Flight-hx"
 record samples-html5 bash test/conformance.sh html5
 register flight "$prior/desktop-sdk"
 record samples-native bash test/conformance.sh 'neko cpp'
) &
wait
