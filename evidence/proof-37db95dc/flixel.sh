#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
mount --bind "$p/runs" /tmp/quimby-23272dff-flixel
for replay in first second; do
  printf '%s %s\n' "$replay" "$(date -u +%FT%TZ)"
  FLIXEL_REPLAY="$replay" bash "$p/run-demo.sh" openfl-flight html5 web
done
