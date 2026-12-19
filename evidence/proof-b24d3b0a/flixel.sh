#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
mount --bind "$p/runs" /tmp/quimby-b24d3b0a-flixel
for mode in stock-openfl openfl-flight; do
 bash "$p/run-demo.sh" "$mode" html5 web &
done
wait
