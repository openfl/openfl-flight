#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$p/../.." && pwd)
mount --bind "$p" /tmp/quimby-a76fc748
p=/tmp/quimby-a76fc748
cd "$root"
. build/quimby-flight-08/gate-env.sh
prior="$root/build-cache/proof-layout/product/build-cache/proof-layout"
export FLIGHT_HX_ROOT="$prior/Flight-hx" FLIGHT_WEB_PACKAGE="$prior/Flight-hx"
export FLIGHT_DESKTOP_PACKAGE="$root/build-cache/proof-71dcf77f/desktop-sdk" FLIGHT_DESKTOP_HAXELIB="$root/build-cache/proof-71dcf77f/desktop-sdk"
export TMPDIR="$p/gate-tmp" HXCPP_COMPILE_CACHE="$prior/hxcpp-cache-samples" HXCPP_COMPILE_THREADS=4
export CHROMIUM="$p/product/test/harness/chromium-flight.sh" CHROMIUM_BINARY=/tmp/integration-chromium
export LIME_TOOLS_SUPPORT=/tmp/integration-flight-hx/.haxelib/lime/8,3,2/src
export LIBGL_ALWAYS_SOFTWARE=1 XDG_SESSION_TYPE=x11 SDL_AUDIODRIVER=dummy SDL_AUDIO_DRIVER=dummy
export GATE_PRODUCT="$p/product" FLIGHT_GATE_OUT="$p/gate-final-out" GATE_STEP_LOGS="$p/gate-final-steps" GATE_STEP_TABLE="$p/gate-final-steps.tsv"
export HAXELIB_PATH="$p/gate-registry"
export FLIGHTHOST_NATIVE_CACHE="$p/toolkit-cache"
mkdir -p "$TMPDIR" "$FLIGHT_GATE_OUT" "$GATE_STEP_LOGS"
register() {
 mkdir -p "$HAXELIB_PATH/$1"
 printf '%s\n' "$2" > "$HAXELIB_PATH/$1/.dev"
}
register hxcpp "$HXCPP_HAXELIB"
register flight "$FLIGHT_DESKTOP_PACKAGE"
register lime "$GATE_PRODUCT/lime"
register openfl "$GATE_PRODUCT/openfl"
register flighthost "$GATE_PRODUCT/host"
printf 'Step\tSource line\tExit\tLog\tCommand\n' > "$GATE_STEP_TABLE"
code=0
xvfb-run -a bash "$p/instrumented-gate.sh" > "$p/logs/gate-final.log" 2>&1 || code=$?
printf '%s\n' "$code" > "$p/logs/gate-final.exit"
