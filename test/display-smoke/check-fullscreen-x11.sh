#!/bin/sh
set -eu

wm=$1
shift
log=$(mktemp)
"$wm" > "$log" &
pid=$!
cleanup() {
  kill "$pid" 2>/dev/null || true
  rm -f "$log"
}
trap cleanup EXIT HUP INT TERM
for attempt in $(seq 1 40); do
  if grep -q '^READY$' "$log"; then break; fi
  sleep 0.05
done
grep -q '^READY$' "$log"
"$@"
