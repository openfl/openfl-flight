#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
mount --bind "$p/runs" /tmp/quimby-flixel-replay
for demo in FlxSound FlxTrailArea FlxPexParser; do
 bash "$p/run-demo.sh" openfl-flight html5 web "$demo"
done
