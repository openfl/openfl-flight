#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$p/../.." && pwd)
mount --bind "$p" /tmp/quimby-71dcf77f
p=/tmp/quimby-71dcf77f
cd "$root"
. build/quimby-flight-08/gate-env.sh
export FLIGHT_DESKTOP_PACKAGE="$p/desktop-sdk"
export FLIGHTHOST_NATIVE_CACHE="$p/toolkit-cache"
export HAXELIB_PATH="$p/timing-registry" TMPDIR="$p/timing-tmp"
mkdir -p "$FLIGHTHOST_NATIVE_CACHE"
for registration in "flight:$FLIGHT_DESKTOP_PACKAGE" "lime:$p/product/lime" "openfl:$p/product/openfl" "flighthost:$p/product/host" "hxcpp:$HXCPP_HAXELIB"; do
  key=${registration%%:*}
  location=${registration#*:}
  mkdir -p "$HAXELIB_PATH/$key"
  printf '%s\n' "$location" > "$HAXELIB_PATH/$key/.dev"
done
cd "$p/product"
python3 "$p/time-build.py" "$p"
