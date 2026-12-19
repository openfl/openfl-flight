#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
mount --bind "$p/runs" /tmp/quimby-haxeflixel-b12
for mode in openfl-flight stock-openfl; do
 bash "$p/run-demo.sh" "$mode" html5 web &
 for runtime in hl cpp; do
  for shard in head tail; do
   bash "$p/run-demo.sh" "$mode" linux "$runtime" "$shard" &
  done
 done
done
wait
