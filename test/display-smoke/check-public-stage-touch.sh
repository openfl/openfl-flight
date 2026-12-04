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

${CC:-cc} "$(dirname "$0")/x11-cursor-image.c" -o "$work/cursor-image" -lXfixes -lX11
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
  mousemove --window "$window" 180 70 sleep 0.05 mousemove 1000 700; then
  cat "$work/probe.log" >&2
  exit 1
fi
wait_for_marker WINDOW-LEFT
xdotool mousemove --window "$window" 70 30 sleep 0.1
initial_arrow=$("$work/cursor-image")
xdotool mousedown 1 mousemove --window "$window" 130 30 sleep 0.06
wait_for_marker LEFT-HELD
if [ "$("$work/cursor-image")" != "$initial_arrow" ]; then
  printf 'The cursor changed while the mouse-down target retained the press.\n' >&2
  exit 1
fi
xdotool mouseup 1 click --repeat 2 1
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

wait_for_cursor() {
  for _ in $(seq 1 60); do
    if [ "$("$work/cursor-image")" = "$1" ]; then return 0; fi
    sleep 0.02
  done
  cat "$work/probe.log" >&2
  printf 'Expected cursor %s, found %s\n' "$1" "$("$work/cursor-image")" >&2
  return 1
}
xdotool mousemove --window "$window" 120 89 sleep 0.1
text_cursor=$("$work/cursor-image")
xdotool mousemove --window "$window" 180 92 sleep 0.1
arrow_cursor=$("$work/cursor-image")
xdotool mousemove --window "$window" 175 68 sleep 0.1
link_cursor=$("$work/cursor-image")
xdotool mousemove --window "$window" 90 70
wait_for_marker BUTTON-HOVER
hand_cursor=$("$work/cursor-image")
if [ "$arrow_cursor" = hidden ] || [ "$arrow_cursor" = "$hand_cursor" ] || [ "$arrow_cursor" = "$text_cursor" ] \
  || [ "$hand_cursor" = hidden ] || [ "$hand_cursor" = "$text_cursor" ] || [ "$text_cursor" = hidden ]; then
  printf 'Expected distinct visible arrow, button, and text cursors. Found %s, %s, %s\n' "$arrow_cursor" "$hand_cursor" "$text_cursor" >&2
  exit 1
fi
if [ "$link_cursor" != "$hand_cursor" ]; then
  printf 'Expected the text link to show the button cursor %s, found %s\n' "$hand_cursor" "$link_cursor" >&2
  exit 1
fi
xdotool key F6
wait_for_cursor "$arrow_cursor"
xdotool key F7
wait_for_cursor "$hand_cursor"
xdotool key F8
wait_for_cursor hidden
xdotool key F9
wait_for_cursor "$text_cursor"
xdotool key F10
wait_for_cursor "$hand_cursor"
xdotool click 1 mousemove --window "$window" 120 89
if ! wait "$probe"; then
  cat "$work/probe.log" >&2
  exit 1
fi
probe=
cat "$work/probe.log"
