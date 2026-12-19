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
export HAXELIB_PATH="$p/curl-timing-registry" TMPDIR="$p/timing-tmp"
mkdir -p "$FLIGHTHOST_NATIVE_CACHE"
for registration in "flight:$FLIGHT_DESKTOP_PACKAGE" "lime:$p/product/lime" "openfl:$p/product/openfl" "flighthost:$p/product/host" "hxcpp:$HXCPP_HAXELIB"; do
  key=${registration%%:*}
  location=${registration#*:}
  mkdir -p "$HAXELIB_PATH/$key"
  printf '%s\n' "$location" > "$HAXELIB_PATH/$key/.dev"
done
cd "$p/product"
python3 "$p/time-curl.py" "$p"
record() {
  local label=$1 code=0
  shift
  "$@" > "$p/logs/$label.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$p/logs/$label.exit"
  return "$code"
}
out="$p/curl-timings"
record curl-cpp-build node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes LimeCurlProbe "$out/cpp" "" "$p/curl.hxml"
record curl-hl-loopback env LD_LIBRARY_PATH="$out/warm${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
  node test/harness/lime-curl-loopback.mjs "${FLIGHT_HL_RUNTIME:-hl}" "$out/warm/app.hl" || :
record curl-cpp-loopback node test/harness/lime-curl-loopback.mjs "$out/cpp/LimeCurlProbe" || :
record curl-hl-ldd env LD_LIBRARY_PATH="$out/warm${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" ldd "$out/warm/flighthost_curl.hdll"
record curl-cpp-ldd env LD_LIBRARY_PATH="$out/cpp${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" ldd "$out/cpp/LimeCurlProbe"
record curl-hl-dynamic readelf -d "$out/warm/flighthost_curl.hdll"
record curl-cpp-dynamic readelf -d "$out/cpp/LimeCurlProbe"
if grep -Eq 'libcurl\.so|not found' "$p/logs/curl-hl-ldd.log" "$p/logs/curl-cpp-ldd.log"; then exit 1; fi
