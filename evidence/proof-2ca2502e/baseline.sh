#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$p/../.." && pwd)
previous="$root/build-cache/proof-c584faa0/product"
mount --bind "$p" /tmp/quimby-2ca2502e
p=/tmp/quimby-2ca2502e
cd "$root"
. build/quimby-flight-08/gate-env.sh
prior="$root/build-cache/proof-layout/product/build-cache/proof-layout"
export TMPDIR="$p/tmp-tests" npm_config_cache="$prior/npm-cache" npm_config_offline=true
export CHROMIUM_BINARY=/tmp/integration-chromium
cd "$previous"
code=0
xvfb-run -a node test/harness/run-js-esm.mjs --flight-root "$prior/Flight-hx" --package all --browser "$PWD/test/harness/chromium-flight.sh" --out-dir "$p/js-harness-previous" > "$p/logs/js-harness-previous.log" 2>&1 || code=$?
printf '%s\n' "$code" > "$p/logs/js-harness-previous.exit"
