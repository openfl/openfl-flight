#!/usr/bin/env bash
set -eo pipefail
p=$(cd "$(dirname "$0")" && pwd)
agent=$(cd "$p/../.." && pwd)
while [[ ! -s "$p/logs/sdk-build.exit" ]]; do sleep 15; done
test "$(cat "$p/logs/sdk-build.exit")" = 0
run() {
  local label=$1 stage=$2 code=0
  shift 2
  unshare -Ur -m bash "$p/$stage.sh" "$@" > "$p/logs/$label-launch.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$p/logs/$label-launch.exit"
  return "$code"
}
mount_gap() {
  local number source outcome log command
  while IFS=$'\t' read -r number source outcome log command; do
    if [[ $number =~ ^[0-9]+$ && $number -ge 106 && $number -le 117 && $outcome != 0 ]] &&
        grep -qi 'Could not read file.*thirdparty' "$p/gate-steps/$log"; then
      return 0
    fi
  done < "$p/gate-steps.tsv"
  return 1
}
run source-patches check-patches
grep -F 'PASS crate patch native/desktop-window/sdl3-src-wm-name.patch @ sdl3-src 3.4.22' "$p/logs/source-patches-launch.log"
grep -F 'PASS Flight source patch native/desktop-window/sdl-transparent-window.patch' "$p/logs/source-patches-launch.log"
run gate gate || :
if [[ -s "$p/gate-steps.tsv" ]] && mount_gap; then
  mv "$p/gate-steps" "$p/gate-first-steps"
  mv "$p/gate-steps.tsv" "$p/gate-first-steps.tsv"
  cp "$p/logs/gate.log" "$p/logs/gate.exit" "$p/logs/gate-launch.exit" "$p/gate-first-steps/"
  "$agent/agent.sh" cache clear gate-output
  run gate gate || :
  if mount_gap; then printf '%s\n' "NativeToolkit mount gap on both runs" > "$p/logs/repeated-mount-gap.log"; fi
fi
for group in text regression; do
  for lane in hl cpp; do run "lime-$group-$lane" lime "$lane" "$group" || :; done
done
run mouse mouse || :
run font font || :
for lane in hl cpp; do run "lime-window-$lane" lime "$lane" window || :; done
