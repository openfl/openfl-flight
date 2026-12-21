#!/usr/bin/env bash
set -eo pipefail
p=$(cd "$(dirname "$0")" && pwd)
agent=$(cd "$p/../.." && pwd)
archive="$agent/repo/evidence/proof-f2c547ed"
while [[ ! -s "$archive/logs/gate-launch.exit" ]]; do sleep 15; done
run() {
  local label=$1 stage=$2 code=0
  shift 2
  unshare -Ur -m bash "$p/$stage.sh" "$@" > "$p/logs/$label-launch.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$p/logs/$label-launch.exit"
  return "$code"
}
run npm matrix npm || :
du -sB1 "$agent/build-cache/gate-output" > "$archive/gate-output-allocated-bytes.txt"
"$agent/agent.sh" cache clear gate-output
for group in flixel native scale9; do run "$group" matrix "$group" || :; done
for group in legacy regression text curl; do
  for lane in hl cpp; do run "lime-$group-$lane" lime "$lane" "$group" || :; done
done
run mouse matrix mouse || :
python3 "$p/collect.py"
