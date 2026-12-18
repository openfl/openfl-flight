#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
mount --bind "$p/runs" /tmp/quimby-haxeflixel-layout
while test ! -s "$p/desktop-build.exit"; do sleep 5; done
test "$(cat "$p/desktop-build.exit")" = 0
for mode in openfl-flight stock-openfl; do bash "$p/run-native-cpp-tail.sh" "$mode" linux cpp & done
wait
