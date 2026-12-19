#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$p/../.." && pwd)
cd "$root"
. build/quimby-flight-08/gate-env.sh
prior="$root/build-cache/proof-layout/product/build-cache/proof-layout"
export PATH="/home/agent/.cargo/bin:$PATH" TMPDIR="$p/tmp"
export CARGO_HOME="$prior/cargo-home" CARGO_BUILD_JOBS=6 CARGO_NET_OFFLINE=true
export npm_config_cache="$prior/npm-cache" npm_config_offline=true
export OPENFL_FLIGHT_STAGE3D_STOCK=1
cd "$p/product"
node scripts/build-flight-desktop.mjs "$prior/Flight-hx" /tmp/integration-flight-hx/.haxelib/lime/8,3,2/templates/bin/hl/include "$p/desktop-sdk"
