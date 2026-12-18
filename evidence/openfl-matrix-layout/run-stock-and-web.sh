#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/../.."
s="$PWD/build-cache/proof-layout"
await_exit() {
 while test ! -s "$1"; do sleep 5; done
}
run_suite() {
 local edition=$1 route=$2 prefix="$s/full-matrix/$1-$2" result=0
 if [[ $route == *chromium || $route == *esm ]]; then
  xvfb-run -a bash "$s/suite.sh" "$edition" "$route" > "$prefix.log" 2>&1 || result=$?
 else
  bash "$s/suite.sh" "$edition" "$route" > "$prefix.log" 2>&1 || result=$?
 fi
 if [[ $route == stock-* && -s "$prefix/results.json" ]]; then
  cp "$prefix/results.json" "$s/full-matrix/stock/$edition-$route.json"
 fi
 printf '%s\n' "$result" > "$prefix.exit"
}
for route in stock-hl stock-cpp stock-chromium; do
 (for edition in 9.5.2 9.6.0-dev; do run_suite "$edition" "$route"; done) &
done
for edition in 9.5.2 9.6.0-dev; do
 (
  await_exit "$s/full-matrix/$edition-stock-chromium.exit"
  run_suite "$edition" flight-chromium
 ) &
done
(
 await_exit "$s/full-matrix/9.5.2-stock-chromium.exit"
 run_suite 9.5.2 flight-lime-chromium
) &
(
 await_exit "$s/full-matrix/9.5.2-stock-chromium.exit"
 await_exit "$s/npm-build.exit"
 if [[ $(cat "$s/npm-build.exit") == 0 ]]; then run_suite 9.5.2 flight-npm-esm; fi
) &
wait
