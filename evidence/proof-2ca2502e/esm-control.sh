#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$p/../.." && pwd)
previous="$root/build-cache/proof-c584faa0"
mount --bind "$p" /tmp/quimby-2ca2502e
p=/tmp/quimby-2ca2502e
cd "$root"
. build/quimby-flight-08/gate-env.sh
prior="$root/build-cache/proof-layout/product/build-cache/proof-layout"
pins="$root/../flight-08-wrap-evidence/pins"
export TMPDIR="$p/tmp-tests" npm_config_cache="$prior/npm-cache" npm_config_offline=true CHROMIUM_BINARY=/tmp/integration-chromium
cd "$previous/product"
code=0
xvfb-run -a python3 -u test/harness/openfl-suite/run.py 9.6.0-dev flight-npm-esm "$p/esm-control" bitmapdata \
 --lime83 /tmp/integration-flight-hx/.haxelib/lime/8,3,2 --utest-archive "$pins/utest-1.13.2.zip" \
 --library "hxp=$pins/hxp.zip" --library "format=$pins/format.zip" --library "hxcpp=$HXCPP_HAXELIB" \
 --flight-sdk "$prior/Flight-hx" --flight-hx "$prior/Flight-hx" --stock-results "$root/evidence/openfl-matrix-b9/9.6.0-dev-stock-chromium.json" \
 --chromium "$PWD/test/harness/chromium-flight.sh" --npm-reference /tmp/integration-openfl-npm/openfl-9.5.2.tgz \
 --npm-package "$previous/npm-package" > "$p/logs/esm-control.log" 2>&1 || code=$?
printf '%s\n' "$code" > "$p/logs/esm-control.exit"
