#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$p/../.." && pwd)
mount --bind "$p" /tmp/quimby-71dcf77f
p=/tmp/quimby-71dcf77f
cd "$root"
. build/quimby-flight-08/gate-env.sh
export FLIGHT_DESKTOP_PACKAGE="$p/desktop-sdk"
export FLIGHTHOST_NATIVE_CACHE="$p/curl-timing-cache"
export HAXELIB_PATH="$p/curl-replay-registry" TMPDIR="$p/timing-tmp"
mkdir -p "$FLIGHTHOST_NATIVE_CACHE"
for registration in "flight:$FLIGHT_DESKTOP_PACKAGE" "lime:$p/product/lime" "openfl:$p/product/openfl" "flighthost:$p/product/host" "hxcpp:$HXCPP_HAXELIB"; do
  key=${registration%%:*}
  location=${registration#*:}
  mkdir -p "$HAXELIB_PATH/$key"
  printf '%s\n' "$location" > "$HAXELIB_PATH/$key/.dev"
done
cd "$p/product"
record() {
  local label=$1 code=0
  shift
  "$@" > "$p/logs/$label.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$p/logs/$label.exit"
  return "$code"
}
out="$p/curl-replay"
for lane in hl cpp; do
  if record "curl-replay-$lane-build" node host/scripts/build-flight-app.mjs "$lane" "$FLIGHT_DESKTOP_PACKAGE" "$p/curl-replay-source" LimeCurlProbe "$out/$lane" "" "$p/curl.hxml"; then
    if [[ "$lane" == hl ]]; then
      record curl-replay-hl-loopback env LD_LIBRARY_PATH="$out/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
        node test/harness/lime-curl-loopback.mjs "${FLIGHT_HL_RUNTIME:-hl}" "$out/hl/app.hl" || :
    else
      record curl-replay-cpp-loopback node test/harness/lime-curl-loopback.mjs "$out/cpp/LimeCurlProbe" || :
    fi
  fi
done
