#!/usr/bin/env bash
set -eo pipefail
p=$(cd "$(dirname "$0")" && pwd)
run() {
  local label=$1 stage=$2 code=0
  shift 2
  unshare -Ur -m bash "$p/$stage.sh" "$@" > "$p/logs/$label-launch.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$p/logs/$label-launch.exit"
}
unset LIME_TEST_CAMERA
run compile compile
for lane in web hl cpp; do
  for group in video camera; do run "$group-$lane" lime "$lane" "$group"; done
done
run regression-cpp lime cpp regression
python3 "$p/collect.py"
