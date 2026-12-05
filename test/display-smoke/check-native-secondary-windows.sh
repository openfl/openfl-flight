#!/bin/sh
set -eu

if [ "$#" -eq 0 ]; then
  printf '%s\n' 'Supply the secondary window probe command and its arguments.' >&2
  exit 2
fi

work=$(mktemp -d)
probe=
cleanup() {
  if [ -n "$probe" ]; then kill "$probe" 2>/dev/null || true; fi
  rm -rf "$work"
}
trap cleanup EXIT HUP INT TERM

SDL_VIDEO_DRIVER=x11 "$@" "$work" > "$work/probe.log" 2>&1 &
probe=$!

fail() {
  cat "$work/probe.log" >&2
  printf '%s\n' "$1" >&2
  exit 1
}

wait_for_marker() {
  for _ in $(seq 1 150); do
    count=$(grep -Fxc "$1" "$work/probe.log" || true)
    if [ "$count" -ge "${2:-1}" ]; then return; fi
    if ! kill -0 "$probe" 2>/dev/null; then break; fi
    sleep 0.04
  done
  fail "Missing secondary-window marker $1."
}

find_window() {
  for xid in $(xdotool search --onlyvisible --pid "$probe" 2>/dev/null); do
    title=$(xdotool getwindowname "$xid" 2>/dev/null || true)
    if [ "$title" = "OpenFL secondary $1" ]; then
      printf '%s\n' "$xid"
      return
    fi
  done
}

wait_for_pixel() (
  label=$1
  expected=$2
  for _ in $(seq 1 120); do
    window=$(find_window "$label")
    if [ -n "$window" ] && timeout 3s import -window "$window" "$work/frame.png" 2>/dev/null; then
      pixel=$(convert "$work/frame.png" -format '%[hex:p{8,8}]' info:)
      case "$pixel" in "$expected"*) printf '%s\n' "$window"; return ;; esac
    fi
    if ! kill -0 "$probe" 2>/dev/null; then break; fi
    sleep 0.04
  done
  fail "Window $label never displayed $expected."
)

click_window() {
  previous=$(grep -Fxc "$2" "$work/probe.log" || true)
  xdotool windowfocus --sync "$1" mousemove --window "$1" 8 8
  wait_for_marker "$2" "$((previous + 1))"
  # SDL's X11 backend can discard button presses within 10 ms of a focus change.
  xdotool sleep 0.04 click 1
}

wait_for_marker READY
owner=$(wait_for_pixel owner B82842)
if [ -n "$(find_window child)" ] || [ -n "$(find_window survivor)" ]; then
  fail 'A secondary window was visible before its owner showed it.'
fi
click_window "$owner" OWNER_POINTER
wait_for_marker SECONDARY_VISIBLE
child=$(wait_for_pixel child 2C9849)
survivor=$(wait_for_pixel survivor 245AB5)
geometry=$(xdotool getwindowgeometry --shell "$child")
if ! printf '%s\n' "$geometry" | grep -Fxq WIDTH=400 || ! printf '%s\n' "$geometry" | grep -Fxq HEIGHT=228; then
  fail 'The secondary window did not open at 400 by 228 pixels.'
fi
click_window "$child" CHILD_POINTER
wait_for_marker CHILD_CLICK
click_window "$survivor" SURVIVOR_POINTER
wait_for_marker SURVIVOR_CLICK
click_window "$owner" OWNER_POINTER
wait_for_marker OWNER_CLOSED
survivor=$(wait_for_pixel survivor 5220C0)
if [ -n "$(find_window owner)" ] || [ -n "$(find_window child)" ]; then
  fail 'A closed native window remained visible.'
fi
click_window "$survivor" SURVIVOR_POINTER
wait_for_marker EXITING
status=0
wait "$probe" || status=$?
probe=
expected=$(printf '%s\n' READY SECONDARY_VISIBLE CHILD_CLICK SURVIVOR_CLICK CHILD_CLOSED OWNER_CLOSED SURVIVOR_CLOSED EXITING)
actual=$(grep -Ex 'READY|SECONDARY_VISIBLE|CHILD_CLICK|SURVIVOR_CLICK|CHILD_CLOSED|OWNER_CLOSED|SURVIVOR_CLOSED|EXITING' "$work/probe.log")
if [ "$actual" != "$expected" ]; then
  fail 'The native secondary windows delivered events out of order.'
fi
cat "$work/probe.log"
exit "$status"
