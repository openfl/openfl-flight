#!/usr/bin/env bash
set -eo pipefail
p=$(cd "$(dirname "$0")" && pwd)
while [[ ! -s "$p/logs/npm-launch.exit" ]]; do sleep 10; done
for dir in "$p/gate-output/"*; do
  case "${dir##*/}" in npm|required-as3) continue ;; esac
  find "$dir" -type f -links 1 -size +1048576c ! -name '*.gz' \
    \( -name '*.o' -o -name '*.a' -o -name '*.bin' -o -name '*.hl' -o -name '*.so' -o -perm -u=x \) \
    -exec nice -n 15 gzip -1 -- {} +
done
df -h "$p"
