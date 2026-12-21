#!/usr/bin/env bash
set -eo pipefail
real=$(cd "$(dirname "$0")" && pwd)
export QUIMBY_AGENT_ROOT=$(cd "$real/../.." && pwd)
export QUIMBY_REPIN_PATH=/tmp/quimby-repin-55de74cd
mount --bind "$real" "$QUIMBY_REPIN_PATH"
. "$real/env.sh"
export HAXELIB_PATH="$p/gate-registry"
export TMPDIR="$p/tmp-final"
mkdir -p "$TMPDIR"
record() {
  local label=$1 code=0
  shift
  "$@" > "$p/logs/$label.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$p/logs/$label.exit"
  return "$code"
}
cd "$p/product"
starling="$agent/repo/build/quimby-dec11/repin/review-as3-inputs/starling-v2.8.tar.gz"
if record as3-starling-swc node scripts/npm/build-swc.mjs "$p/as3-starling-npm"; then
  record as3-starling-replay xvfb-run -a node scripts/npm/check-as3-samples.mjs \
    "$OPENFL_AS3_SAMPLES" "$OPENFL_AS3_GENERATOR" "$p/as3-starling-npm" "$p/as3-starling-replay" \
    "--reference=$OPENFL_NPM_REFERENCE" "--starling=$starling" --flash-aliases || :
fi
cd "$p/followup"
printf '%s\n' '-D tools' '-D harness_compare' '-D harness_package=display' '-D HXCPP_CHECK_POINTER' '-D HXCPP_STACK_TRACE' > "$p/display-native.hxml"
for lane in hl cpp; do
  out="$p/followup-out/display-host-$lane"
  if record "followup-display-host-$lane-build" node host/scripts/build-flight-app.mjs "$lane" "$FLIGHT_DESKTOP_PACKAGE" \
    test/harness/src harness.Main "$out" '' "$p/display-native.hxml"; then
    if [[ "$lane" == hl ]]; then
      cmd=("$FLIGHT_HL_RUNTIME" "$out/app.hl")
    else
      cmd=("$out/Main")
    fi
    record "followup-display-host-$lane-run" env "LD_LIBRARY_PATH=$out:$LD_LIBRARY_PATH" xvfb-run -a "${cmd[@]}" || :
  fi
done
