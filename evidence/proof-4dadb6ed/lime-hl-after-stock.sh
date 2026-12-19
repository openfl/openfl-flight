#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
file="$p/logs/lime-unit-stock-hl-run.log"
for attempt in {1..160}; do
 if grep -q '^LIME_UNIT .*"complete":true' "$file"; then
  unshare -Ur --mount --propagation private bash "$p/lime-unit.sh" flight hl &
  full=$!
  LIME_UNIT_CLASSES="$(cat "$p/lime-hl-classes.txt")" unshare -Ur --mount --propagation private bash "$p/lime-unit.sh" flight hl -previous-coverage &
  coverage=$!
  LIME_UNIT_CLASSES='^graphics\.ImagePixelTest$' unshare -Ur --mount --propagation private bash "$p/lime-unit.sh" flight hl -pixel &
  pixels=$!
  wait "$full" "$coverage" "$pixels"
  exit
 fi
 sleep 5
done
exit 1
