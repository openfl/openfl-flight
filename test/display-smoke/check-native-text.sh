#!/bin/sh
set -eu

if [ "$#" -lt 2 ]; then
  printf '%s\n' 'Supply the absolute fixture font path and the native probe command.' >&2
  exit 2
fi
font=$1
shift
fixtures=$(dirname "$0")/src
work=$(mktemp -d)
mkdir "$work/storage"
probe=
cleanup() {
  if [ -n "$probe" ]; then kill "$probe" 2>/dev/null || true; fi
  rm -r "$work"
}
trap cleanup EXIT HUP INT TERM

cc "$fixtures/NativeDesktopTextPixels.c" -lX11 -o "$work/pixels"
SDL_VIDEO_DRIVER=x11 "$@" "$font" "$work/storage" > "$work/probe.log" 2>&1 &
probe=$!
for _ in $(seq 1 150); do
  if ! kill -0 "$probe" 2>/dev/null; then break; fi
  if grep -q '^OPENFL_NATIVE_TEXT_READY$' "$work/probe.log"; then
    window=$(xdotool search --onlyvisible --pid "$probe" | head -n 1)
    if [ -n "$window" ] && "$work/pixels" "$window"; then
      touch "$work/storage/checked"
      wait "$probe"
      probe=
      cat "$work/probe.log"
      exit 0
    fi
  fi
  sleep 0.05
done
cat "$work/probe.log" >&2
printf '%s\n' 'The visible RichText frame did not contain the expected glyph and background colors.' >&2
exit 1
