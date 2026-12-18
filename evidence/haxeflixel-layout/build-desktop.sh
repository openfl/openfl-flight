#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
cd "$p/../.."
prior="$PWD/build-cache/proof-layout/product/build-cache/proof-layout"
. build/quimby-flight-08/gate-env.sh
export PATH="/home/agent/.cargo/bin:$PATH" TMPDIR="$p/sdk-tmp"
export CARGO_HOME="$prior/cargo-home" CARGO_BUILD_JOBS=6 CARGO_NET_OFFLINE=true
export npm_config_cache="$prior/npm-cache" npm_config_offline=true OPENFL_FLIGHT_STAGE3D_STOCK=1
cd "$p/product"
code=0
node scripts/build-flight-desktop.mjs "$prior/Flight-hx" /tmp/integration-flight-hx/.haxelib/lime/8,3,2/templates/bin/hl/include "$p/desktop-sdk" > "$p/desktop-build.log" 2>&1 || code=$?
printf '%s\n' "$code" > "$p/desktop-build.exit"
