#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$p/../.." && pwd)
mount --bind "$p" /tmp/quimby-a76fc748
p=/tmp/quimby-a76fc748
cd "$root"
. build/quimby-flight-08/gate-env.sh
export FLIGHT_DESKTOP_PACKAGE="$root/build-cache/proof-71dcf77f/desktop-sdk"
export FLIGHTHOST_NATIVE_CACHE="$p/toolkit-cache"
export HAXELIB_PATH="$p/cold-registry" TMPDIR="$p/cold-tmp"
mkdir -p "$FLIGHTHOST_NATIVE_CACHE"
for registration in "flight:$FLIGHT_DESKTOP_PACKAGE" "lime:$p/product/lime" "openfl:$p/product/openfl" "flighthost:$p/product/host" "hxcpp:$HXCPP_HAXELIB"; do
  key=${registration%%:*}
  location=${registration#*:}
  mkdir -p "$HAXELIB_PATH/$key"
  printf '%s\n' "$location" > "$HAXELIB_PATH/$key/.dev"
done
cd "$p/product"
export FLIGHTHOST_NATIVE_CACHE="$p/cold-toolkit-cache"
export HXCPP_COMPILE_CACHE="$p/cold-hxcpp-cache" HXCPP_COMPILE_THREADS=4
mkdir -p "$TMPDIR" "$FLIGHTHOST_NATIVE_CACHE" "$HXCPP_COMPILE_CACHE"
python3 "$p/cold.py" "$p"
