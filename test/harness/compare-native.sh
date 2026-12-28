#!/bin/bash
# The fixture harness on HashLink or hxcpp, built by lime's tools with lime-flight's own Flight binary, as an
# application is: test/harness/compare-native.sh <hl|cpp> [harness define ...]
# Defines select scenarios, as harness_package=display or harness_scenario=geom/point; the default is every scenario.
# Run from the repository root, where the fixtures are read. The output directory is HARNESS_OUT, or build/test/harness-<target>.
set -euo pipefail
target=${1:?usage: test/harness/compare-native.sh <hl|cpp> [define ...]}
shift
case "$target" in hl | cpp) ;; *) echo "Unknown target $target" >&2; exit 2 ;; esac
out=${HARNESS_OUT:-$PWD/build/test/harness-$target}
package=${FLIGHT_DESKTOP_PACKAGE:-$(node lime/tools/flight/flight-native.mjs --hashlink)}
mkdir -p "$out"
project="$out/harness.hxml"
{
	grep -v '^\s*#' "test/harness/compare-$target.hxml"
	selected=no
	for define in "$@"; do
		echo "-D $define"
		case "$define" in harness_package=* | harness_scenario=*) selected=yes ;; esac
	done
	[ $selected = yes ] || echo "-D harness_package=all"
} > "$project"
node lime/tools/flight/build-flight-app.mjs "$target" "$package" test/harness/src harness.Main "$out" "" "$project"
if [ "$target" = hl ]; then
	# The HashLink lime-flight's tools build, as the gate runs applications on, unless FLIGHT_HL_RUNTIME names another
	runtime=${FLIGHT_HL_RUNTIME:-$(node lime/tools/flight/hashlink-runtime.mjs)/hl}
	LD_LIBRARY_PATH="$out${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" ${HARNESS_DISPLAY:-xvfb-run -a} "$runtime" "$out/app.hl"
else
	${HARNESS_DISPLAY:-xvfb-run -a} "$out/Main"
fi
