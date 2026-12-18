#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/../.."
p="$PWD/build-cache/proof-29972c0c"
s="$p/product/build-cache/proof-29972c0c"
export CHROMIUM_BINARY=/tmp/integration-chromium
prepare_stock() {
  stock="$p/stock-rerun/$1-stock-$2"
  if [[ $2 == chromium ]]; then stock="$p/stock-angle/$1-stock-$2"; fi
  while test ! -s "$stock.exit"; do sleep 5; done
  test -s "$stock/results.json"
  local target="$s/full-matrix/stock/$1-stock-$2.json"
  local stage
  stage="$(mktemp "$s/full-matrix/stock/.reference.XXXXXX")"
  cp "$stock/results.json" "$stage"
  mv "$stage" "$target"
}
run_suite() {
 local edition=$1 route=$2
 local runtime=${route##*-}
 local prefix="$s/full-matrix/$edition-$route"
 local code=0
 if [[ $route == flight-npm-esm ]]; then runtime=chromium; fi
 prepare_stock "$edition" "$runtime"
 if [[ $runtime == chromium ]]; then
   xvfb-run -a bash "$s/full-matrix.sh" "$edition" "$route" > "$prefix.log" 2>&1 || code=$?
 else
   bash "$s/full-matrix.sh" "$edition" "$route" > "$prefix.log" 2>&1 || code=$?
 fi
 printf '%s\n' "$code" > "$prefix.exit"
}
for edition in 9.5.2 9.6.0-dev; do
 (run_suite "$edition" flight-chromium) &
done
(
 while test ! -s "$s/npm-build.exit"; do sleep 5; done
 test "$(cat "$s/npm-build.exit")" = 0
 run_suite 9.5.2 flight-npm-esm
) &
for route in flight-sdl-hl flight-winit-hl flight-sdl-cpp flight-winit-cpp; do
 (
  while test ! -s "$s/desktop-build.exit"; do sleep 5; done
  test "$(cat "$s/desktop-build.exit")" = 0
  for edition in 9.5.2 9.6.0-dev; do run_suite "$edition" "$route"; done
 ) &
done
(
 while test ! -s "$s/desktop-build.exit" || test ! -s "$s/samples-html5.exit"; do sleep 5; done
 test "$(cat "$s/desktop-build.exit")" = 0
 code=0
 bash "$s/samples.sh" 'neko cpp' "$s/desktop-sdk" > "$s/samples-native.log" 2>&1 || code=$?
 printf '%s\n' "$code" > "$s/samples-native.exit"
) &
wait
