#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
until [[ -s "$p/stock-openfl-web-split-single.exit" ]]; do sleep 5; done
mount --bind "$p/runs" /tmp/quimby-c104a9d1
bash "$p/run-demo.sh" stock-openfl html5 web input-single
