#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
while [[ ! -s "$p/logs/gate-final.exit" ]]; do
  sleep 15
done
mount --bind "$p/runs" /tmp/quimby-23272dff-flixel
for mode in stock-openfl openfl-flight; do
  printf '%s %s start\n' "$(date -u +%FT%TZ)" "$mode"
  FLIXEL_REPLAY=quiet bash "$p/run-demo.sh" "$mode" html5 web
  printf '%s %s exit %s\n' "$(date -u +%FT%TZ)" "$mode" "$(cat "$p/$mode-web-quiet.exit")"
done
