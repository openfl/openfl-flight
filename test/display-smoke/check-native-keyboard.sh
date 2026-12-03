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

SDL_VIDEO_DRIVER=x11 "$@" "$work/storage" > "$work/probe.log" 2>&1 &
probe=$!
for _ in $(seq 1 100); do
  if grep -q '^OPENFL_NATIVE_KEYBOARD_READY$' "$work/probe.log"; then break; fi
  if ! kill -0 "$probe" 2>/dev/null; then
    cat "$work/probe.log" >&2
    exit 1
  fi
  sleep 0.04
done
if ! grep -q '^OPENFL_NATIVE_KEYBOARD_READY$' "$work/probe.log"; then
  cat "$work/probe.log" >&2
  exit 1
fi

window=
for _ in $(seq 1 100); do
  window=$(xdotool search --onlyvisible --name '^OpenFL keyboard smoke$' | head -n 1)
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
# Let Winit process the focus transition before the key is held down.
sleep 0.2
xdotool key a
if ! wait "$probe"; then
  cat "$work/probe.log" >&2
  exit 1
fi
probe=
cat "$work/probe.log"
