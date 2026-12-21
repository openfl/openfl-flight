#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
while [[ ! -s "$p/logs/rebuild.exit" ]]; do sleep 15; done
test "$(cat "$p/logs/rebuild.exit")" = 0
case "$1" in
  gate) unshare -Ur -m bash "$p/gate.sh" ;;
  focused)
    for lane in hl cpp; do
      code=0
      unshare -Ur -m bash "$p/unit.sh" "$lane" focused || code=$?
      printf '%s\n' "$code" > "$p/logs/unit-focused-$lane-launch.exit"
    done
    ;;
  regression)
    code=0
    unshare -Ur -m bash "$p/unit.sh" hl regression || code=$?
    printf '%s\n' "$code" > "$p/logs/unit-regression-hl-launch.exit"
    ;;
esac
