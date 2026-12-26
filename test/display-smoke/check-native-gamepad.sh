#!/bin/sh
set -eu

fixture=
bridge=false
symbols=
# --symbols <file>: read the SDL internals' addresses from that debug-symbols file (lime-flight's tools keep one beside its
# cached, stripped package: <package>.symbols/<library path>.debug) instead of the library itself
if [ "${1:-}" = --symbols ]; then
  symbols=$(realpath "$2")
  shift 2
fi
if [ "${1:-}" = --bridge ]; then
  bridge=true
  shift
fi
if [ "${1:-}" = --compile ]; then
  fixture=$(realpath -m "$2")
  shift 2
fi
if [ "$#" -lt 2 ] || { [ -z "$fixture" ] && [ "$bridge" = false ] && [ "$#" -lt 3 ]; }; then
  printf '%s\n' 'Supply the Flight shared library, SDL3 include directory and the native probe command.' >&2
  exit 2
fi

lib=$(realpath "$1")
sdl_include=$2
shift 2
root=$(CDPATH='' cd -- "$(dirname "$0")/../.." && pwd)
work=$(mktemp -d)
trap 'rm -r "$work"' EXIT HUP INT TERM
mkdir "$work/storage"
nm "${symbols:-$lib}" > "$work/symbols"
get_symbol() {
  awk -v name="${1}_REAL" '$3 == name { print "0x" $1; found = 1; exit } END { if (!found) exit 1 }' "$work/symbols"
}

if [ "$bridge" = true ]; then
  for name in SDL_AttachVirtualJoystick SDL_CloseJoystick SDL_DetachVirtualJoystick SDL_GUIDToString SDL_GetGamepadGUIDForID SDL_GetGamepadMappingForGUID SDL_GetJoystickGUID SDL_IsGamepad SDL_OpenJoystick SDL_SetJoystickVirtualAxis SDL_SetJoystickVirtualButton SDL_SetJoystickVirtualHat SDL_StringToGUID SDL_UpdateJoysticks SDL_free; do
    address=$(get_symbol "$name")
    printf '#define %s (*(__typeof__(&%s))(sdl_base + %s))\n' "$name" "$name" "$address"
  done > "$work/flight-sdl-bridge-symbols.h"
  include=$(realpath "$(dirname "$lib")/../../include")
  cc -Wall -Wextra -Werror -DFLIGHT_HOST_SDL_SERVICES -I "$sdl_include" -I "$include" -I "$work" -I "$root/lime/native/flight/desktop-gamepad" \
    "$root/test/display-smoke/src/NativeDesktopGamepadBridgeSmoke.c" "$lib" -ldl -lm -o "$work/bridge"
  LD_LIBRARY_PATH="$(dirname "$lib")${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" "$work/bridge" "$work/storage"
  exit 0
fi

attach=$(get_symbol SDL_AttachVirtualJoystick)
open=$(get_symbol SDL_OpenJoystick)
axis=$(get_symbol SDL_SetJoystickVirtualAxis)
button=$(get_symbol SDL_SetJoystickVirtualButton)
hat=$(get_symbol SDL_SetJoystickVirtualHat)
update=$(get_symbol SDL_UpdateJoysticks)
close=$(get_symbol SDL_CloseJoystick)
detach=$(get_symbol SDL_DetachVirtualJoystick)
cc -fPIC -shared -Wall -Wextra -Werror -I "$sdl_include" -I "$root/lime/native/flight/desktop-gamepad" \
  "-DSDL_FIXTURE_ATTACH=$attach" "-DSDL_FIXTURE_OPEN=$open" "-DSDL_FIXTURE_AXIS=$axis" \
  "-DSDL_FIXTURE_BUTTON=$button" "-DSDL_FIXTURE_HAT=$hat" "-DSDL_FIXTURE_UPDATE=$update" \
  "-DSDL_FIXTURE_CLOSE=$close" "-DSDL_FIXTURE_DETACH=$detach" \
  "$root/test/display-smoke/src/NativeDesktopGamepadHostFixture.c" -ldl -o "$work/fixture.so"

if [ -n "$fixture" ]; then
  cp "$work/fixture.so" "$fixture"
  exit 0
fi

for mode in virtual fail; do
  OPENFL_FLIGHT_TEST_GAMEPAD=$mode OPENFL_GAMEPAD_FIXTURE_LIBRARY=$lib SDL_VIDEO_DRIVER=x11 \
    LD_PRELOAD="$work/fixture.so" "$@" "$work/storage"
done
