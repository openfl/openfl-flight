#!/bin/sh
set -eu

fixture=
if [ "${1:-}" = --compile ]; then
  fixture=$(realpath -m "$2")
  shift 2
fi
if [ "$#" -lt 2 ] || { [ -z "$fixture" ] && [ "$#" -lt 3 ]; }; then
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
nm "$lib" > "$work/symbols"
get_symbol() {
  awk -v name="${1}_REAL" '$3 == name { print "0x" $1; found = 1; exit } END { if (!found) exit 1 }' "$work/symbols"
}

attach=$(get_symbol SDL_AttachVirtualJoystick)
open=$(get_symbol SDL_OpenJoystick)
axis=$(get_symbol SDL_SetJoystickVirtualAxis)
button=$(get_symbol SDL_SetJoystickVirtualButton)
hat=$(get_symbol SDL_SetJoystickVirtualHat)
update=$(get_symbol SDL_UpdateJoysticks)
close=$(get_symbol SDL_CloseJoystick)
detach=$(get_symbol SDL_DetachVirtualJoystick)
cc -fPIC -shared -Wall -Wextra -Werror -I "$sdl_include" -I "$root/native/desktop-gamepad" \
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
