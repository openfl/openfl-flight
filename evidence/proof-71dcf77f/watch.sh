#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
while [[ ! -s "$p/logs/rebuild.exit" ]]; do sleep 5; done
test "$(cat "$p/logs/rebuild.exit")" = 0
record() {
  local lane=$1 code=0
  shift
  "$@" > "$p/logs/$lane-launch.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$p/logs/$lane-launch.exit"
}
record timing unshare -Ur -m bash "$p/timing.sh"
record lime unshare -Ur -m bash "$p/lime.sh" &
record gate unshare -Ur -m bash "$p/gate.sh" &
while [[ ! -s "$p/gate-final-steps.tsv" && ! -s "$p/logs/gate-launch.exit" ]]; do sleep 3; done
if [[ -s "$p/gate-final-steps.tsv" ]]; then
  python3 -u "$p/share-finished-libraries.py" > "$p/logs/scratch-library-dedup.log" 2>&1 &
  while [[ ! -s "$p/logs/gate-launch.exit" ]]; do
    if awk -F '\t' 'NR > 1 && $5 ~ /cpp .* NativeURLLoaderLoopback / && $3 == 0 { ready=1 } END{exit !ready}' "$p/gate-final-steps.tsv"; then
      record linked bash "$p/ldd.sh"
      break
    fi
    sleep 5
  done
fi
wait
