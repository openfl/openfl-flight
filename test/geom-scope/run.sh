#!/bin/bash
# A geom call that throws gives back its Flight values (FlightGeometryScope): test/geom-scope/run.sh <hl|cpp>
# Built by lime's app builder with lime-flight's own Flight binary, as the harness is. Run from the repository root.
# The output directory is GEOM_SCOPE_OUT, or build/test/geom-scope-<target>.
set -euo pipefail
target=${1:?usage: test/geom-scope/run.sh <hl|cpp>}
case "$target" in hl | cpp) ;; *) echo "Unknown target $target" >&2; exit 2 ;; esac
out=${GEOM_SCOPE_OUT:-$PWD/build/test/geom-scope-$target}
package=${FLIGHT_DESKTOP_PACKAGE:-$(node lime/tools/flight/flight-native.mjs --hashlink)}
mkdir -p "$out"
project="$out/geom-scope.hxml"
# The harness compare's defines, so hxcpp's null checks throw a catchable error as HashLink's do
grep -v '^\s*#' "test/harness/compare-$target.hxml" | grep -v harness_compare > "$project"
node lime/tools/flight/build-flight-app.mjs "$target" "$package" test/geom-scope/src GeometryScopeTest "$out" "" "$project"
if [ "$target" = hl ]; then
	runtime=${FLIGHT_HL_RUNTIME:-$(node lime/tools/flight/hashlink-runtime.mjs)/hl}
	LD_LIBRARY_PATH="$out${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" "$runtime" "$out/app.hl"
else
	"$out/GeometryScopeTest"
fi
