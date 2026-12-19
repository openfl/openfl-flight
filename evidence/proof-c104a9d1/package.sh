#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$p/../.." && pwd)
mount --bind "$p" /tmp/quimby-c104a9d1
p=/tmp/quimby-c104a9d1
cd "$root"
. build/quimby-flight-08/gate-env.sh
prior="$root/build-cache/proof-layout/product/build-cache/proof-layout"
export TMPDIR="$p/tmp" npm_config_cache="$prior/npm-cache" npm_config_offline=true
export CHROMIUM="$p/product/test/harness/chromium-flight.sh" CHROMIUM_BINARY=/tmp/integration-chromium
cd "$p/product"
record() {
 local name=$1 code=0
 shift
 "$@" > "$p/logs/$name.log" 2>&1 || code=$?
 printf '%s\n' "$code" > "$p/logs/$name.exit"
 return "$code"
}
record npm-build node scripts/npm/build.mjs "$prior/Flight-hx" /tmp/integration-openfl-npm/reference "$p/npm-package"
record swc node scripts/npm/build-swc.mjs "$p/npm-package"
record royale-aliases xvfb-run -a node scripts/npm/check-royale.mjs "$p/npm-package" --flash-aliases &
record royale-as3-starling xvfb-run -a node scripts/npm/check-as3-samples.mjs "$OPENFL_AS3_SAMPLES" "$OPENFL_AS3_GENERATOR" "$p/npm-package" "$p/as3" --reference=/tmp/integration-openfl-npm/reference --starling="$root/build/quimby-dec11/repin/review-as3-inputs/starling-v2.8.tar.gz" --flash-aliases &
wait
