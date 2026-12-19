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
export HAXELIB_PATH="$p/http-registry" TMPDIR="$p/http-tmp"
mkdir -p "$FLIGHTHOST_NATIVE_CACHE"
for registration in "flight:$FLIGHT_DESKTOP_PACKAGE" "lime:$p/product/lime" "openfl:$p/product/openfl" "flighthost:$p/product/host" "hxcpp:$HXCPP_HAXELIB"; do
  key=${registration%%:*}
  location=${registration#*:}
  mkdir -p "$HAXELIB_PATH/$key"
  printf '%s\n' "$location" > "$HAXELIB_PATH/$key/.dev"
done
cd "$p/product"
mkdir -p "$TMPDIR"
record() {
  local label=$1 code=0
  shift
  "$@" > "$p/logs/$label.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$p/logs/$label.exit"
  return "$code"
}
out="$p/http"
prior="$root/build-cache/proof-layout/product/build-cache/proof-layout"
export HXCPP_COMPILE_CACHE="$prior/hxcpp-cache-samples" HXCPP_COMPILE_THREADS=4
for lane in hl cpp; do
  if record "http-$lane-build" node host/scripts/build-flight-app.mjs "$lane" "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes LimeHTTPRequestProbe "$out/$lane" "" "$p/curl.hxml"; then
    if [[ "$lane" == hl ]]; then
      record http-hl-loopback env LD_LIBRARY_PATH="$out/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
        node test/harness/lime-http-host.mjs "${FLIGHT_HL_RUNTIME:-hl}" "$out/hl/app.hl" || :
    else
      record http-cpp-loopback node test/harness/lime-http-host.mjs "$out/cpp/LimeHTTPRequestProbe" || :
    fi
  fi
done
