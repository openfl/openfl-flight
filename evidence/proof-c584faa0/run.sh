#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$p/../.." && pwd)
mount --bind "$p/runs" /tmp/quimby-c584faa0
(
 cd "$repo"
 . build/quimby-flight-08/gate-env.sh
 prior="$repo/build-cache/proof-layout/product/build-cache/proof-layout"
 export TMPDIR="$p/tmp" npm_config_cache="$prior/npm-cache" npm_config_offline=true
 cd "$p/product"
 code=0
 node scripts/npm/build.mjs "$prior/Flight-hx" /tmp/integration-openfl-npm/reference "$p/npm-package" > "$p/logs/npm-build.log" 2>&1 || code=$?
 printf '%s\n' "$code" > "$p/logs/npm-build.exit"
) &
bash "$p/run-demo.sh" stock-openfl html5 web &
HAXEFLIXEL_FORCE_HOST=sdl bash "$p/run-native.sh" stock-openfl linux hl single &
wait
