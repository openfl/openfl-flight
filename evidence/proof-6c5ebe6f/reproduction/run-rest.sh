#!/usr/bin/env bash
set -eo pipefail
p=$(cd "$(dirname "$0")" && pwd)
agent=$(cd "$p/../.." && pwd)
archive="$agent/repo/evidence/proof-6c5ebe6f"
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
catalog="$agent/build-cache/verify-fa6a3d11"
archive_catalog_code=0
(
  set -e
  test -s "$archive/catalog-fa6a3d11-tested-tree.txt" &&
  git -C "$catalog/product" diff --exit-code "$(git -C "$p/product" rev-parse HEAD)" HEAD -- native scripts/build-flight-desktop.mjs host/scripts/flight-pin.mjs &&
  unshare -Ur -m bash "$catalog/catalog.sh" &&
  unshare -Ur -m bash "$catalog/matrix.sh" catalog
) > "$p/logs/catalog-launch.log" 2>&1 || archive_catalog_code=$?
printf '%s\n' "$archive_catalog_code" > "$p/logs/catalog-launch.exit"
for log in "$catalog"/logs/catalog-*.log "$catalog"/logs/catalog-*.exit; do
  if [[ -f "$log" ]]; then cp "$log" "$p/logs/"; fi
done
if [[ -s "$catalog/catalog-browser/result.json" ]]; then
  cp "$catalog/catalog-browser/result.json" "$archive/catalog-browser.json"
fi
for group in legacy regression text curl storage; do
  for lane in hl cpp; do run "lime-$group-$lane" lime "$lane" "$group" || :; done
done
if [[ -s "$p/logs/lime-curl-cpp-run.exit" ]] && [[ "$(cat "$p/logs/lime-curl-cpp-run.exit")" != 0 ]] &&
  grep -Fq 'testCollectingWhileHandlesAreMadeOnAnotherThread: FAILURE' "$p/logs/lime-curl-cpp-run.log"; then
  for attempt in 2 3; do
    sed "s/curl-cpp-replay/curl-cpp-attempt-$attempt/g" "$p/curl-replay.sh" > "$p/curl-attempt.sh"
    run "curl-cpp-attempt-$attempt" curl-attempt || :
    if [[ "$(cat "$p/logs/curl-cpp-attempt-$attempt.exit")" == 0 ]]; then break; fi
  done
fi
run mouse matrix mouse || :
python3 "$p/collect.py"
