agent=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
cached=/tmp/quimby-0a9cb9eb
mount --bind "$agent/build-cache" "$cached"
cd "$agent/repo"
. build/quimby-flight-08/gate-env.sh
. "$agent/cache-env.sh"
p="$cached/verify-0a9cb9eb"
export TMPDIR="$cached/tmp" HXCPP_COMPILE_CACHE="$cached/hxcpp" HXCPP_COMPILE_THREADS=4
export FLIGHT_GATE_OUT="$cached/gate-output"
export FLIGHT_HX_ROOT="$cached/repin-55de74cd/flight-hx" FLIGHT_WEB_PACKAGE="$cached/repin-55de74cd/flight-hx"
export FLIGHT_DESKTOP_PACKAGE="$p/desktop-sdk" FLIGHT_DESKTOP_HAXELIB="$p/desktop-sdk"
export FLIGHTHOST_NATIVE_CACHE="$cached/native-toolkit"
export LIME_TOOLS_SUPPORT=/tmp/integration-flight-hx/.haxelib/lime/8,3,2/src
export CHROMIUM="$p/product/test/harness/chromium-flight.sh" CHROMIUM_BINARY=/tmp/integration-chromium
export LIBGL_ALWAYS_SOFTWARE=1 XDG_SESSION_TYPE=x11 SDL_AUDIODRIVER=dummy SDL_AUDIO_DRIVER=dummy
export OPENFL_FLIGHT_STAGE3D_STOCK=1
export PATH="$cached/x11-tools/usr/bin:$PATH"
