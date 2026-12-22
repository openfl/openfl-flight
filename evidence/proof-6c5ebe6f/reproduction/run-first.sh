#!/usr/bin/env bash
set -eo pipefail
p=$(cd "$(dirname "$0")" && pwd)
agent=$(cd "$p/../.." && pwd)
archive="$agent/repo/evidence/proof-6c5ebe6f"
while [[ ! -s "$archive/logs/sdk-build.exit" ]]; do sleep 10; done
test "$(cat "$archive/logs/sdk-build.exit")" = 0
run() {
  local label=$1 stage=$2 code=0
  shift 2
  unshare -Ur -m bash "$p/$stage.sh" "$@" > "$p/logs/$label-launch.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$p/logs/$label-launch.exit"
  return "$code"
}
run source-patches check-patches
test "$(grep -c '^PASS ' "$p/logs/source-patches-launch.log")" = 4
run gate gate || :
cp "$p/gate-steps.tsv" "$archive/"
cp -a "$p/gate-steps" "$archive/"
cp "$p"/logs/gate*.{log,exit} "$archive/logs/"
