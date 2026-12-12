#!/bin/sh
set -eu

log=$(mktemp)
"$@" > "$log" 2>&1 &
app=$!
trap 'kill "$app" 2>/dev/null || true; cat "$log"; rm -f "$log"' EXIT
trap 'exit 1' INT TERM

window=
for attempt in $(seq 1 100); do
    window=$(xwininfo -root -tree | awk '/"Lime Mouse Lock Probe"/ {print $1; exit}')
    if test -n "$window" && grep -qx 'READY Lime Mouse Lock Probe' "$log"; then
        break
    fi
    sleep 0.03
done
test -n "$window"
grep -qx 'READY Lime Mouse Lock Probe' "$log"
xdotool windowfocus --sync "$((window))"
xdotool mousemove --window "$((window))" 40 30

for attempt in $(seq 1 100); do
    if grep -qx LOCKED "$log"; then
        break
    fi
    sleep 0.03
done
grep -qx LOCKED "$log"
for movement in 1 2 3 4 5 6; do
    xdotool mousemove_relative -- 40 0
    sleep 0.04
done

wait "$app"
grep -qx 'PASS native Lime relative mouse mode' "$log"
