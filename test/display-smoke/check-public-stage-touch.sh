#!/bin/sh
set -eu

work=$(mktemp -d)
mkdir "$work/storage"
: > "$work/probe.log"
probe=
cleanup() {
  if [ -n "$probe" ]; then kill "$probe" 2>/dev/null || true; fi
  rm -rf "$work"
}
trap cleanup EXIT HUP INT TERM

SDL_VIDEO_DRIVER=x11 "$@" "$work/storage" > "$work/probe.log" 2>&1 &
probe=$!
wait_for_marker() {
  for _ in $(seq 1 100); do
    if grep -qx "OPENFL_STAGE_$1" "$work/probe.log"; then return 0; fi
    if ! kill -0 "$probe" 2>/dev/null; then break; fi
    sleep 0.05
  done
  cat "$work/probe.log" >&2
  return 1
}
wait_for_marker READY
window=
for _ in $(seq 1 100); do
  window=$(xdotool search --onlyvisible --pid "$probe" | head -n 1)
  if [ -z "$window" ]; then
    window=$(xdotool search --onlyvisible --any --name --class '^(OpenFL Stage touch probe|PublicStageTouchProbe)$' | head -n 1)
  fi
  if [ -n "$window" ]; then break; fi
  if ! kill -0 "$probe" 2>/dev/null; then break; fi
  sleep 0.05
done

if [ -z "$window" ] || ! xdotool windowfocus --sync "$window" \
  mousemove --window "$window" 70 30 sleep 0.05 mousedown 1 \
  mousemove --window "$window" 130 30 sleep 0.06 mouseup 1 click --repeat 2 1; then
  cat "$work/probe.log" >&2
  exit 1
fi
wait_for_marker KEYBOARD
if ! xdotool key --delay 70 ctrl+c ctrl+x space Tab Tab a x; then
  cat "$work/probe.log" >&2
  exit 1
fi
wait_for_marker FOCUS
root_window=$(xwininfo -root | awk '/Window id:/ { print $4 }')
xdotool windowfocus --sync "$root_window"
wait_for_marker BLURRED
xdotool windowfocus --sync "$window"
wait_for_marker DRAG
if ! xdotool mousemove --window "$window" 50 70 sleep 0.05 mousedown 1 \
    mousemove --window "$window" 149 86 sleep 0.06 mouseup 1 mousemove --window "$window" 120 89; then
  cat "$work/probe.log" >&2
  exit 1
fi
wait_for_marker BUTTON
xdotool mousemove --window "$window" 90 70 sleep 0.05 click 1 mousemove --window "$window" 120 89
if ! wait "$probe"; then
  cat "$work/probe.log" >&2
  exit 1
fi
probe=
cat "$work/probe.log"
