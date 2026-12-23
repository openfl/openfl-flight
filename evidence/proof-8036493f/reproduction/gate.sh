#!/usr/bin/env bash
set -eo pipefail
. "$(dirname "$0")/env.sh"
export GATE_PRODUCT="$p/product" GATE_STEP_LOGS="$p/gate-steps" GATE_STEP_TABLE="$p/gate-steps.tsv"
export HAXELIB_PATH="$p/gate-registry"
mkdir -p "$GATE_STEP_LOGS" "$HAXELIB_PATH"
for lib in "hxcpp:$HXCPP_HAXELIB" "flight:$FLIGHT_DESKTOP_PACKAGE" "lime:$GATE_PRODUCT/lime" "openfl:$GATE_PRODUCT/openfl" "flighthost:$GATE_PRODUCT/host"; do
  mkdir -p "$HAXELIB_PATH/${lib%%:*}"
  printf '%s\n' "${lib#*:}" > "$HAXELIB_PATH/${lib%%:*}/.dev"
done
printf 'Step\tSource line\tExit\tLog\tCommand\n' > "$GATE_STEP_TABLE"
code=0
xvfb-run -a bash "$p/instrumented-gate.sh" > "$p/logs/gate.log" 2>&1 || code=$?
printf '%s\n' "$code" > "$p/logs/gate.exit"
exit "$code"
