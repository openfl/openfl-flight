#!/bin/sh
set -eu

if [ "$#" -eq 0 ]; then
  printf '%s\n' 'Supply the native application lifecycle probe command and its arguments.' >&2
  exit 2
fi

work=$(mktemp -d)
mkdir "$work/storage"
probe=
cleanup() {
  if [ -n "$probe" ]; then kill "$probe" 2>/dev/null || true; fi
  rm -r "$work"
}
trap cleanup EXIT HUP INT TERM

SDL_VIDEO_DRIVER=x11 "$@" "$work/storage" > "$work/probe.log" 2>&1 &
probe=$!
wait_for_marker() {
  for _ in $(seq 1 100); do
    if grep -Fxq "$1" "$work/probe.log"; then return; fi
    if ! kill -0 "$probe" 2>/dev/null; then break; fi
    sleep 0.04
  done
  cat "$work/probe.log" >&2
  printf 'Missing lifecycle marker %s\n' "$1" >&2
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
  printf '%s\n' 'The application lifecycle probe did not map a visible window.' >&2
  exit 1
fi
xdotool windowfocus --sync "$window"
wait_for_marker FOCUSED
xdotool windowfocus --sync 1
wait_for_marker FOCUS_REQUESTED
# Under Xvfb there may be no window manager to honor Window.focus().
xdotool windowfocus --sync "$window"
wait_for_marker REFOCUSED
xdotool key q
wait_for_marker WINDOW_CLOSE_VETOED

status=0
wait "$probe" || status=$?
probe=
cat "$work/probe.log"
if [ "$status" -ne 29 ]; then
  printf 'Expected exit 29, got %s\n' "$status" >&2
  exit 1
fi
