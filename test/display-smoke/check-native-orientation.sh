#!/bin/sh
set -eu

if [ "$#" -lt 3 ]; then
  printf '%s\n' 'Supply the Flight shared library, SDL3 include directory and the native probe command.' >&2
  exit 2
fi

library=$(realpath "$1")
sdl_include=$2
shift 2
root=$(CDPATH='' cd -- "$(dirname "$0")/../.." && pwd)
work=$(mktemp -d)
trap 'rm -r "$work"' EXIT HUP INT TERM
nm "$library" > "$work/symbols"
get_symbol() {
  awk -v name="${1}_REAL" '$3 == name { print "0x" $1; found = 1; exit } END { if (!found) exit 1 }' "$work/symbols"
}

displays=$(get_symbol SDL_GetDisplays)
push=$(get_symbol SDL_PushEvent)
free=$(get_symbol SDL_free)
cc -fPIC -shared -Wall -Wextra -Werror -I "$sdl_include" -I "$root/lime/native/flight/desktop-window" -I "$root/lime/native/flight/desktop-display" \
  "-DSDL_FIXTURE_DISPLAYS=$displays" "-DSDL_FIXTURE_PUSH=$push" "-DSDL_FIXTURE_FREE=$free" \
  "$root/test/display-smoke/src/NativeDesktopOrientationFixture.c" -ldl -o "$work/fixture.so"

OPENFL_DISPLAY_ORIENTATION_FIXTURE=$library SDL_VIDEO_DRIVER=x11 LD_PRELOAD="$work/fixture.so" "$@"
