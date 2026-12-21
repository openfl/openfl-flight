#!/usr/bin/env bash
set -eo pipefail
real=$(cd "$(dirname "$0")" && pwd)
export QUIMBY_AGENT_ROOT=$(cd "$real/../.." && pwd)
export QUIMBY_REPIN_PATH=/tmp/quimby-repin-55de74cd
mount --bind "$real" "$QUIMBY_REPIN_PATH"
. "$real/env.sh"
export GATE_PRODUCT="$p/product" GATE_STEP_LOGS="$p/gate-steps" GATE_STEP_TABLE="$p/gate-steps.tsv"
export HAXELIB_PATH="$p/gate-registry"
mkdir -p "$GATE_STEP_LOGS" "$HAXELIB_PATH"
for lib in "hxcpp:$HXCPP_HAXELIB" "flight:$FLIGHT_DESKTOP_PACKAGE" "lime:$GATE_PRODUCT/lime" "openfl:$GATE_PRODUCT/openfl" "flighthost:$GATE_PRODUCT/host"; do
  mkdir -p "$HAXELIB_PATH/${lib%%:*}"
  printf '%s\n' "${lib#*:}" > "$HAXELIB_PATH/${lib%%:*}/.dev"
done
cp "$p/gate-checkpoint.tsv" "$GATE_STEP_TABLE"
code=0
xvfb-run -a bash "$p/instrumented-gate-resume.sh" > "$p/logs/gate.log" 2>&1 || code=$?
printf '%s\n' "$code" > "$p/logs/gate.exit"
