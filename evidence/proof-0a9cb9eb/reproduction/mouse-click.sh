#!/usr/bin/env bash
set -eo pipefail
. "$(dirname "$0")/env.sh"
export LC_ALL=C.UTF-8 QUIMBY_MOUSE_CLICK=1 OPENFL_FLIGHT_TEST_BACKEND=sdl
export LD_LIBRARY_PATH="$p/mouse-cpp:$LD_LIBRARY_PATH"
cd "$p/product"
timeout 120 xvfb-run -a sh -x "$p/mouse-lock-xdotool.sh" "$p/mouse-cpp/LimeMouseLockProbe"
