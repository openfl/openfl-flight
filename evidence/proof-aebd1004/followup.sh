#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
until [[ -s "$p/stock-openfl-web.exit" ]]; do sleep 5; done
unshare -Ur --mount --propagation private bash "$p/native-followup.sh" hl &
hl=$!
unshare -Ur --mount --propagation private bash "$p/native-followup.sh" cpp &
cpp=$!
wait "$hl" || true
wait "$cpp" || true
unshare -Ur --mount --propagation private bash "$p/fixed-replay.sh"
