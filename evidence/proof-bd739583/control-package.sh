#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$p/../.." && pwd)
mount --bind "$p" /tmp/quimby-bd739583
p=/tmp/quimby-bd739583
cd "$root"
. build/quimby-flight-08/gate-env.sh
prior="$root/build-cache/proof-layout/product/build-cache/proof-layout"
export TMPDIR="$p/tmp" npm_config_cache="$prior/npm-cache" npm_config_offline=true
export CHROMIUM="$p/product/test/harness/chromium-flight.sh" CHROMIUM_BINARY=/tmp/integration-chromium
cd "$root/build-cache/proof-2ca2502e/product"
record() {
 local name=$1 code=0
 shift
 "$@" > "$p/logs/$name.log" 2>&1 || code=$?
 printf '%s\n' "$code" > "$p/logs/$name.exit"
 return "$code"
}
record control-npm-build node scripts/npm/build.mjs "$prior/Flight-hx" /tmp/integration-openfl-npm/reference "$p/control-package"
