#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
mount --bind "$p/runs" /tmp/quimby-haxeflixel-layout
for mode in openfl-flight stock-openfl; do
 bash "$p/run-demo.sh" "$mode" html5 web &
done
while test ! -s "$p/desktop-build.exit"; do sleep 5; done
if test "$(cat "$p/desktop-build.exit")" = 0; then
 for mode in openfl-flight stock-openfl; do
  (for runtime in hl cpp; do bash "$p/run-demo.sh" "$mode" linux "$runtime"; done) &
 done
fi
wait
