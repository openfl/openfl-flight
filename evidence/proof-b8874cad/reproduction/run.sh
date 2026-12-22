#!/usr/bin/env bash
set -eo pipefail
p=$(cd "$(dirname "$0")" && pwd)
agent=$(cd "$p/../.." && pwd)
e="$agent/repo/evidence/proof-b8874cad"
while [[ ! -s "$e/tested-tree.txt" ]]; do sleep 2; done
git -C "$p/product" diff --exit-code "$(git -C "$agent/build-cache/verify-6c5ebe6f/product" rev-parse HEAD)" HEAD -- native scripts/build-flight-desktop.mjs host/scripts/flight-pin.mjs
run() {
  local label=$1 stage=$2 code=0
  shift 2
  unshare -Ur -m bash "$p/$stage.sh" "$@" > "$p/logs/$label-launch.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$p/logs/$label-launch.exit"
}
for lane in hl cpp; do run "websocket-$lane" lime "$lane" websocket; done
run websocket-web lime web websocket-web
for lane in hl cpp web; do run "socket-$lane" lime "$lane" socket; done
run compile compile
run regression-cpp lime cpp regression
