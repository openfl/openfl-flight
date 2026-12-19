#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
mount --bind "$p/runs" /tmp/quimby-c104a9d1
bash "$p/run-demo.sh" stock-openfl html5 web &
bash "$p/run-demo.sh" openfl-flight html5 web &
wait
