#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
mount --bind "$p/runs" /tmp/quimby-c584faa0
for demo in FlxSound FlxTrailArea FlxPexParser; do
 bash "$p/run-default-replay.sh" openfl-flight html5 web "$demo"
done
