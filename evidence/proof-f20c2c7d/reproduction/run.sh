#!/usr/bin/env bash
set -eo pipefail
p=$(cd "$(dirname "$0")" && pwd)
run() {
  local label=$1 stage=$2 code=0
  shift 2
  unshare -Ur -m bash "$p/$stage.sh" "$@" > "$p/logs/$label-launch.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$p/logs/$label-launch.exit"
}
if [[ "$1" == npm ]]; then
  while [[ ! -s "$p/logs/gate-launch.exit" ]]; do sleep 10; done
  run npm matrix npm
  exit
fi
while [[ ! -s "$p/logs/sdk.exit" ]]; do sleep 10; done
test "$(cat "$p/logs/sdk.exit")" = 0
if [[ "$1" == suites ]]; then
  for group in catalog native scale9 mouse; do run "$group" matrix "$group"; done
  for group in legacy regression text curl storage webview videobytes frameloop; do
    for lane in hl cpp; do run "lime-$group-$lane" lime "$lane" "$group"; done
  done
  if [[ -s "$p/logs/lime-curl-cpp-run.exit" ]] && [[ "$(cat "$p/logs/lime-curl-cpp-run.exit")" != 0 ]] &&
    grep -Fq 'testCollectingWhileHandlesAreMadeOnAnotherThread: FAILURE' "$p/logs/lime-curl-cpp-run.log"; then
    for attempt in 2 3; do
      sed "s/curl-cpp-replay/curl-cpp-attempt-$attempt/g" "$p/curl-replay.sh" > "$p/curl-attempt.sh"
      run "curl-cpp-attempt-$attempt" curl-attempt
      if [[ "$(cat "$p/logs/curl-cpp-attempt-$attempt.exit")" == 0 ]]; then break; fi
    done
  fi
else
  run vulkan vulkan
  for group in audioinput resourceleak; do
    for lane in hl cpp; do run "lime-$group-$lane" lime "$lane" "$group"; done
  done
fi
