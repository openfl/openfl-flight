#!/bin/sh
set -eu

: "${FLIGHT_HX_ROOT:?Set FLIGHT_HX_ROOT to the prepared pinned Flight-hx checkout}"
: "${FLIGHT_WEB_PACKAGE:?Set FLIGHT_WEB_PACKAGE to the extracted Flight ESM package}"
: "${FLIGHT_DESKTOP_PACKAGE:?Set FLIGHT_DESKTOP_PACKAGE to the extracted Flight desktop package}"
: "${OPENFL_NPM_REFERENCE:?Set OPENFL_NPM_REFERENCE to the extracted openfl@9.5.2 package}"

cd "$(dirname "$0")/../.."
out="${FLIGHT_GATE_OUT:-$PWD/build/test/flight-app}"
node scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app BrowserFlightSmoke "$out/web" test/flight-app/assets
node test/flight-app/check-web.mjs "$out/web"
node scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeDisplayFrameSmoke "$out/hl"
node scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeDisplayFrameSmoke "$out/cpp"

unset WAYLAND_DISPLAY WAYLAND_SOCKET
LD_LIBRARY_PATH="$out/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
  xvfb-run -a test/display-smoke/check-native.sh "${FLIGHT_HL_RUNTIME:-hl}" "$out/hl/app.hl"
xvfb-run -a test/display-smoke/check-native.sh "$out/cpp/NativeDisplayFrameSmoke"
node scripts/npm/build.mjs "$FLIGHT_HX_ROOT" "$OPENFL_NPM_REFERENCE" "$out/npm"
node scripts/npm/smoke.cjs "$out/npm"
