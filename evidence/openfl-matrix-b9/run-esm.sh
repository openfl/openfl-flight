#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
export BQ_REPO="$(cd "$p/../.." && pwd)"
mount --bind "$p" /tmp/quimby-openfl-b9
cd /tmp/quimby-openfl-b9
s="$PWD/product/build-cache/proof-b9"
while test ! -s "$s/full-matrix/9.5.2-stock-chromium.exit"; do sleep 5; done
test -s "$s/npm-package/lib/openfl/Lib.hx"
test -d "$s/npm-package/lib-esm"
prefix="$s/full-matrix/9.5.2-flight-npm-esm"
code=0
xvfb-run -a bash "$s/suite.sh" 9.5.2 flight-npm-esm > "$prefix.log" 2>&1 || code=$?
printf '%s\n' "$code" > "$prefix.exit"
