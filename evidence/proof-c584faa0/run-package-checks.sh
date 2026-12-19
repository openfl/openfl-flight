#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
export BQ_REPO="$(cd "$p/../.." && pwd)"
mount --bind "$p" /tmp/quimby-c584-checks
p=/tmp/quimby-c584-checks
s="$p/product/build-cache/proof-c584faa0"
while test ! -s "$p/logs/npm-build.exit"; do sleep 5; done
test "$(cat "$p/logs/npm-build.exit")" = 0
cd "$BQ_REPO"
. build/quimby-flight-08/gate-env.sh
export CHROMIUM="$p/product/test/harness/chromium-flight.sh" CHROMIUM_BINARY=/tmp/integration-chromium
export TMPDIR="$p/tmp" npm_config_offline=true
cd "$p/product"
record() {
 local name=$1 code=0
 shift
 "$@" > "$p/logs/$name.log" 2>&1 || code=$?
 printf '%s\n' "$code" > "$p/logs/$name.exit"
}
record npm-esm xvfb-run -a bash "$s/suite.sh" 9.5.2 flight-npm-esm &
(
 record swc node scripts/npm/build-swc.mjs "$p/npm-package"
 test "$(cat "$p/logs/swc.exit")" = 0
 record royale-aliases xvfb-run -a node scripts/npm/check-royale.mjs "$p/npm-package" --flash-aliases &
 record royale-as3-starling xvfb-run -a node scripts/npm/check-as3-samples.mjs "$OPENFL_AS3_SAMPLES" "$OPENFL_AS3_GENERATOR" "$p/npm-package" "$p/as3"   --reference=/tmp/integration-openfl-npm/reference --starling="$BQ_REPO/build/quimby-dec11/repin/review-as3-inputs/starling-v2.8.tar.gz" --flash-aliases &
 wait
) &
wait
