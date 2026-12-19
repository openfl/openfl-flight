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
until [[ -s "$p/logs/npm-build.exit" ]]; do sleep 2; done
test "$(cat "$p/logs/npm-build.exit")" = 0
record npm-smoke node scripts/npm/smoke.cjs "$p/npm-package"
