#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
mount --bind "$p/runs" /tmp/quimby-c104a9d1
for mode in stock-openfl openfl-flight; do
 until [[ -s "$p/$mode-web.exit" ]]; do sleep 5; done
done
bash "$p/run-previous-demo.sh" stock-openfl html5 web pex-single
if grep -q 'SplitScreen.*artwork mismatch' "$p/stock-openfl-web.log"; then
 bash "$p/run-demo.sh" stock-openfl html5 web split-single
fi
