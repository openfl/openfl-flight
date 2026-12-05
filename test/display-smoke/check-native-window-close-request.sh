#!/bin/sh
set -eu

if [ "$#" -eq 0 ]; then
  printf '%s\n' 'Supply the native window close probe command and its arguments.' >&2
  exit 2
fi

source_dir=$(CDPATH= cd -- "$(dirname -- "$0")/src" && pwd)
work=$(mktemp -d)
probe=
cleanup() {
  if [ -n "$probe" ]; then kill "$probe" 2>/dev/null || true; fi
  rm -r "$work"
}
trap cleanup EXIT HUP INT TERM
"${CC:-cc}" "$source_dir/X11WindowCloseRequest.c" -o "$work/close" -lX11

SDL_VIDEO_DRIVER=x11 "$@" "$work" > "$work/probe.log" 2>&1 &
probe=$!
wait_for_marker() {
  for _ in $(seq 1 100); do
    if grep -Fxq "$1" "$work/probe.log"; then return; fi
    if ! kill -0 "$probe" 2>/dev/null; then break; fi
    sleep 0.04
  done
  cat "$work/probe.log" >&2
  printf 'Missing close probe marker %s\n' "$1" >&2
  exit 1
}

wait_for_marker READY
window=
for _ in $(seq 1 100); do
  window=$(xdotool search --onlyvisible --pid "$probe" | head -n 1)
  if [ -n "$window" ]; then break; fi
  if ! kill -0 "$probe" 2>/dev/null; then break; fi
  sleep 0.04
done
if [ -z "$window" ]; then
  cat "$work/probe.log" >&2
  printf '%s\n' 'The close request probe did not map a visible window.' >&2
  exit 1
fi

"$work/close" "$window"
wait_for_marker VETO_FRAME
"$work/close" "$window"
wait_for_marker EXITING
status=0
wait "$probe" || status=$?
probe=
cat "$work/probe.log"
exit "$status"
