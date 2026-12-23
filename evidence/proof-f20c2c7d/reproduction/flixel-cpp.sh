#!/usr/bin/env bash
set -eo pipefail
p=$(cd "$(dirname "$0")" && pwd)
while [[ ! -s "$p/logs/sdk.exit" ]]; do sleep 10; done
test "$(cat "$p/logs/sdk.exit")" = 0
run_pair() {
  local suffix=$1 filter=$2 demos mode
  demos=$(jq -r "$filter" "$p/product/test/display-smoke/haxeflixel-demos.json")
  local -a jobs=()
  for mode in stock-openfl openfl-flight; do
    variant="$mode${suffix:+-$suffix}"
    cp -a --reflink=auto "$p/hxcpp-flixel" "$p/hxcpp-flixel-$variant"
    QUIMBY_FLIXEL_DEMOS="$demos" QUIMBY_FLIXEL_CPP_CACHE="hxcpp-flixel-$variant" \
      unshare -Ur -m bash "$p/flixel-native-early.sh" "$mode" cpp "$suffix" &
    jobs+=("$!")
  done
  for job in "${jobs[@]}"; do wait "$job"; done
}
run_pair "" '[.[:22][] | .demo] | join(",")' &
head=$!
while [[ ! -s "$p/logs/flixel-html5-openfl-flight.exit" ]]; do sleep 10; done
run_pair tail '[.[22:][] | .demo] | join(",")'
wait "$head"
