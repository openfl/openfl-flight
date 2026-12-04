#!/bin/sh
set -eu

if [ "$#" -eq 0 ]; then
  printf '%s\n' 'Supply the native keyboard probe command and its arguments.' >&2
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

: > "$work/probe.log"
SDL_VIDEO_DRIVER=x11 "$@" "$work/storage" > "$work/probe.log" 2>&1 &
probe=$!
wait_for_marker() {
  for _ in $(seq 1 100); do
    if grep -q "^$1\$" "$work/probe.log"; then return; fi
    if ! kill -0 "$probe" 2>/dev/null; then break; fi
    sleep 0.04
  done
  cat "$work/probe.log" >&2
  exit 1
}
wait_for_marker OPENFL_NATIVE_KEYBOARD_READY

window=
for _ in $(seq 1 100); do
  window=$(xdotool search --onlyvisible --pid "$probe" | head -n 1)
  if [ -n "$window" ]; then break; fi
  if ! kill -0 "$probe" 2>/dev/null; then break; fi
  sleep 0.04
done
if [ -z "$window" ]; then
  cat "$work/probe.log" >&2
  printf '%s\n' 'The keyboard probe did not map a visible window.' >&2
  exit 1
fi
xdotool windowfocus --sync "$window"
# Send the key while the host may still be processing the focus change.
xdotool key a
wait_for_marker OPENFL_NATIVE_KEYBOARD_FOCUSED
# PointerRoot is X11's special focus value for returning focus to the screen.
xdotool windowfocus --sync 1
wait_for_marker OPENFL_NATIVE_KEYBOARD_BLURRED
xdotool windowfocus --sync "$window"
if ! wait "$probe"; then
  cat "$work/probe.log" >&2
  exit 1
fi
probe=
cat "$work/probe.log"
