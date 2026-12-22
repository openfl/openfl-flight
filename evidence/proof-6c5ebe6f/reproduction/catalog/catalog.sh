#!/usr/bin/env bash
set -eo pipefail
. "$(dirname "$0")/env.sh"
for lib in "hxcpp:$HXCPP_HAXELIB" "flight:$FLIGHT_DESKTOP_PACKAGE" "lime:$p/product/lime" "openfl:$p/product/openfl" "flighthost:$p/product/host"; do
  mkdir -p "$p/gate-registry/${lib%%:*}"
  printf '%s\n' "${lib#*:}" > "$p/gate-registry/${lib%%:*}/.dev"
done
