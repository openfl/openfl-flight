#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/../.."
p="$PWD/build-cache/proof-3e3deb12"
. build/quimby-flight-08/gate-env.sh
export PATH="/home/agent/.cargo/bin:$PATH" TMPDIR="$p/tmp"
export CARGO_HOME="$p/cargo-home" CARGO_BUILD_JOBS=6 CARGO_NET_OFFLINE=false
export npm_config_cache="$p/npm-cache" npm_config_offline=false
export OPENFL_FLIGHT_STAGE3D_STOCK=1
case $1 in
 desktop)
  node scripts/build-flight-desktop.mjs "$p/Flight-hx" /tmp/integration-flight-hx/.haxelib/lime/8,3,2/templates/bin/hl/include "$p/desktop-sdk" --allow-network
  ;;
 npm)
  node scripts/npm/build.mjs "$p/Flight-hx" /tmp/integration-openfl-npm/reference "$p/npm-package"
  ;;
esac
