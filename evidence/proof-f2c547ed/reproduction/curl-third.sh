#!/usr/bin/env bash
set -eo pipefail
. "$(dirname "$0")/env.sh"
export OPENFL_FLIGHT_TEST_BACKEND=sdl SDL_VIDEODRIVER=x11 SDL_VIDEO_DRIVER=x11
export LD_LIBRARY_PATH="/tmp/integration-flight-hx/.haxelib/lime/8,3,2/templates/bin/hl/Linux64:$LD_LIBRARY_PATH"
unset WAYLAND_DISPLAY WAYLAND_SOCKET
unset HTTP_PROXY HTTPS_PROXY ALL_PROXY FTP_PROXY NO_PROXY http_proxy https_proxy all_proxy ftp_proxy no_proxy
cd "$p/lime-curl-cpp"
code=0
timeout 900 xvfb-run -a ./bin/linux/bin/TestMain > "$p/logs/curl-cpp-attempt-3.log" 2>&1 || code=$?
printf '%s\n' "$code" > "$p/logs/curl-cpp-attempt-3.exit"
