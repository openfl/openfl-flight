#!/bin/sh
set -eu

source_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
run_dir=$(mktemp -d)
trap 'rm -rf "$run_dir"' EXIT
"${CC:-cc}" "$source_dir/src/X11WindowNotificationActions.c" -o "$run_dir/actions" -lX11

log="$run_dir/probe.log"
"$@" > "$log" 2>&1 &
app=$!
trap 'kill "$app" 2>/dev/null || true; cat "$log"; rm -rf "$run_dir"' EXIT
trap 'exit 1' INT TERM

window=
for attempt in $(seq 1 100); do
    window=$(xwininfo -root -tree | awk '/"Lime X11 Notices Probe"/ {print $1; exit}')
    if test -n "$window" && grep -qx 'READY Lime X11 Notices Probe' "$log"; then
        break
    fi
    sleep 0.04
done
test -n "$window"
grep -qx 'READY Lime X11 Notices Probe' "$log"
for action in unmap map expose maximize normalize minimize restore reparent; do
    "$run_dir/actions" "$window" "$action"
    sleep 0.12
done

wait "$app"
grep -qx 'PASS native Lime X11 window notifications' "$log"
