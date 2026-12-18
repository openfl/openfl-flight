#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
export BQ_REPO="$(cd "$p/../.." && pwd)"
mount --bind "$p" /tmp/quimby-openfl-b9
cd /tmp/quimby-openfl-b9
for dir in / /tmp "$PWD" "$PWD/product"; do test ! -e "${dir%/}/.haxelib"; done
s="$PWD/product/build-cache/proof-b9"
for mode in desktop npm; do
 (
  code=0
  bash "$s/build-sdks.sh" "$mode" > "$s/$mode-build.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$s/$mode-build.exit"
 ) &
done
bash "$s/run-routes.sh" &
wait
