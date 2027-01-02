#!/bin/bash
# Lime 8.4.0's own unit suite on lime-flight, gated against stock: test/harness/lime/gate-unit.sh <hl|cpp> [classes]
# The candidate project registers the cases stock passes in the committed stock results (stock/lime-8.4.0-<target>.log,
# recorded with `check-unit.py record` from a stock run under ALSOFT_DRIVERS=null), runs them through lime-flight's
# `lime test` with SDL's dummy output, so the audio cases play as stock's did, and compares. It exits non-zero when a
# stock-passing case fails or reports nothing, unless not-applicable.json lists it. Run from the repository root, with
# lime registered as this clone's lime (the gate's registrations). The output directory is LIME_UNIT_OUT, or
# build/test/lime-unit-<target>.
set -euo pipefail
target=${1:?usage: test/harness/lime/gate-unit.sh <hl|cpp> [class regex]}
classes=${2:-.}
case "$target" in hl) flag=-hl ;; cpp) flag= ;; *) echo "Unknown target $target" >&2; exit 2 ;; esac
here=test/harness/lime
stock="$here/stock/lime-8.4.0-$target.log"
out=${LIME_UNIT_OUT:-$PWD/build/test/lime-unit-$target}
rm -rf "$out"
mkdir -p "$(dirname "$out")"
# The stock results were recorded with GStreamer, WebKitGTK, x11-utils and xdg-utils installed; name any that are missing
# before building, as their cases would otherwise skip and be reported as mismatches
python3 "$here/check-runtime-packages.py"
python3 "$here/check-unit.py" prepare "$out" --stock-log "$stock" --classes "$classes"
log="$out.log"
status=0
(
	cd "$out"
	export SDL_AUDIO_DRIVER=dummy
	unset ALSOFT_DRIVERS WAYLAND_DISPLAY WAYLAND_SOCKET
	timeout "${LIME_UNIT_TIMEOUT:-5400}" ${LIME_UNIT_DISPLAY:-xvfb-run -a} haxelib run lime test linux $flag -release -Dtravis
) > "$log" 2>&1 || status=$?
grep -E "^(assertations|successes|errors|failures):" "$log" || true
[ "$status" = 0 ] || echo "The Lime suite exited $status (log: $log); the comparison below gates it"
python3 "$here/check-unit.py" compare "$stock" "$log" --classes "$classes"
