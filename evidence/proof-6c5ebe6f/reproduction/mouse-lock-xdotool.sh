#!/bin/sh
set -eu

# --focus-change moves focus to another X client while locked, then back, between the movements.
focus_change=false
if test "${1:-}" = --focus-change; then
    focus_change=true
    shift
    export LIME_MOUSE_LOCK_FOCUS=1
fi

wait_line() {
    for attempt in $(seq 1 100); do
        if grep -qx "$1" "$log"; then
            return 0
        fi
        sleep 0.03
    done
    grep -qx "$1" "$log"
}

log=$(mktemp)
other=
"$@" > "$log" 2>&1 &
app=$!
trap 'kill "$app" 2>/dev/null || true; test -z "$other" || kill "$other" 2>/dev/null || true; cat "$log"; rm -f "$log"' EXIT
trap 'exit 1' INT TERM

window=
for attempt in $(seq 1 100); do
    window=$(xdotool search --onlyvisible --name "^Lime Mouse Lock Probe$" 2>/dev/null | head -n 1)
    if test -n "$window" && grep -qx 'READY Lime Mouse Lock Probe' "$log"; then
        break
    fi
    sleep 0.03
done
test -n "$window"
grep -qx 'READY Lime Mouse Lock Probe' "$log"
xdotool windowfocus --sync "$((window))"
xdotool mousemove --window "$((window))" 40 30
if test "${QUIMBY_MOUSE_CLICK:-0}" = 1; then
    xdotool click 1
fi

wait_line LOCKED
if $focus_change; then
    for movement in 1 2; do
        xdotool mousemove_relative -- 40 0
        sleep 0.04
    done
    xmessage -name lime-mouse-lock-focus -geometry +300+200 focus &
    other=$!
    focus=
    for attempt in $(seq 1 100); do
        focus=$(xdotool search --onlyvisible --classname lime-mouse-lock-focus 2>/dev/null | head -n 1 || true)
        test -z "$focus" || break
        sleep 0.03
    done
    test -n "$focus"
    xdotool windowfocus --sync "$focus"
    wait_line BLURRED
    xdotool windowfocus --sync "$((window))"
    wait_line REFOCUSED
    for movement in 1 2 3 4; do
        xdotool mousemove_relative -- 40 0
        sleep 0.04
    done
    wait "$app"
    grep -qx 'PASS native Lime relative mouse mode across a focus change' "$log"
    exit 0
fi
for movement in 1 2 3 4 5 6; do
    xdotool mousemove_relative -- 40 0
    sleep 0.04
done

wait "$app"
grep -qx 'PASS native Lime relative mouse mode' "$log"
