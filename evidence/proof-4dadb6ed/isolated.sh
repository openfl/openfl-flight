#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
until [[ -s "$p/stock-openfl-web.exit" ]]; do sleep 5; done
mount --bind "$p/runs" /tmp/quimby-4dadb6ed
bash "$p/run-demo.sh" stock-openfl html5 web filters-single
