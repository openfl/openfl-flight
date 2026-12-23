#!/usr/bin/env bash
set -eo pipefail
p=$(cd "$(dirname "$0")" && pwd)
compress() {
  [[ -d "$1" ]] || return 0
  find "$1" -type f -links 1 -size +1048576c ! -name '*.gz' \
    \( -name '*.o' -o -name '*.a' -o -name '*.bin' -o -name '*.hl' -o -name '*.so' -o -perm -u=x \) \
    -exec nice -n 15 gzip -1 -- {} +
}
compress "$p/vulkan-smoke/Export"
compress "$p/hxcpp-vulkan"
while [[ ! -s "$p/logs/gate-launch.exit" ]]; do sleep 10; done
if [[ "$(cat "$p/logs/gate-launch.exit")" = 0 ]] &&
  [[ "$(awk -F '\t' '$1 == 172 {print $3}' "$p/gate-steps.tsv")" = 0 ]]; then
  for dir in "$p/gate-output/"*; do
    case "${dir##*/}" in npm|required-as3) continue ;; esac
    compress "$dir"
  done
fi
df -h "$p"
