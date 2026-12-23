agent=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
cached=/tmp/quimby-6c5ebe6f
mount --bind "$agent/build-cache" "$cached"
cd "$agent/repo"
. build/quimby-flight-08/gate-env.sh
. "$agent/cache-env.sh"
p="$cached/verify-f20c2c7d"
export TMPDIR="$cached/tmp" HXCPP_COMPILE_CACHE="$p/hxcpp-suite" HXCPP_CACHE_MB=0 HXCPP_COMPILE_THREADS=4
case "${0##*/}" in
  gate.sh) ;;
  vulkan.sh) export HXCPP_COMPILE_CACHE="$p/hxcpp-vulkan" ;;
  lime.sh|matrix.sh|curl-*.sh)
    export HXCPP_COMPILE_CACHE="$p/hxcpp-native"
    exec 8>"$p/hxcpp-native.lock"
    flock -x 8
    ;;
esac
export FLIGHT_GATE_OUT="$p/gate-output"
export FLIGHT_HX_ROOT="$cached/verify-6c5ebe6f/sources/flight-hx" FLIGHT_WEB_PACKAGE="$cached/verify-6c5ebe6f/sources/flight-hx"
export FLIGHT_DESKTOP_PACKAGE="$p/desktop-sdk" FLIGHT_DESKTOP_HAXELIB="$p/desktop-sdk"
export FLIGHTHOST_NATIVE_CACHE="$cached/native-toolkit"
export LIME_TOOLS_SUPPORT=/tmp/integration-flight-hx/.haxelib/lime/8,3,2/src
export CHROMIUM="$p/product/test/harness/chromium-flight.sh" CHROMIUM_BINARY=/tmp/integration-chromium
export LIBGL_ALWAYS_SOFTWARE=1 XDG_SESSION_TYPE=x11 SDL_AUDIODRIVER=dummy SDL_AUDIO_DRIVER=dummy
export OPENFL_FLIGHT_STAGE3D_STOCK=1
export PATH="$cached/x11-tools/usr/bin:$PATH"
export CARGO_HOME="$cached/cargo-home"
export PATH="/home/agent/.rustup/toolchains/1.96.0-x86_64-unknown-linux-gnu/bin:$PATH"
unset WAYLAND_DISPLAY WAYLAND_SOCKET
