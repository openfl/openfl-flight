#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$p/../.." && pwd)
mount --bind "$p" /tmp/quimby-openfl-b9
cd /tmp/quimby-openfl-b9
p="$PWD"
s="$p/product/build-cache/proof-b9"
while test ! -s "$s/full-matrix/9.5.2-flight-npm-esm.exit"; do sleep 5; done
pushd "$repo" > /dev/null
. build/quimby-flight-08/gate-env.sh
popd > /dev/null
export TMPDIR="$s/tmp" npm_config_cache="$s/npm-cache" npm_config_offline=true
unset HAXELIB_PATH HAXE_COMMAND
cd "$p/npm-budget-product"
code=0
node scripts/npm/build.mjs "$s/Flight-hx" /tmp/integration-openfl-npm/reference "$p/npm-budget-package" > "$s/npm-build-budget-fixed.log" 2>&1 || code=$?
printf '%s\n' "$code" > "$s/npm-build-budget-fixed.exit"
