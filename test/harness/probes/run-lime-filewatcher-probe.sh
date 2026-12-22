#!/bin/sh
# Builds LimeFileWatcherProbe for HashLink and hxcpp and compares what each prints with LimeFileWatcherProbe.expected.
# Takes the gate's environment: FLIGHT_DESKTOP_PACKAGE (the extracted Flight desktop package), FLIGHT_HL_RUNTIME
# (defaults to hl) and the hxcpp toolchain. Run it from the repository root, with an output directory:
#   sh test/harness/probes/run-lime-filewatcher-probe.sh <out>
set -eu
: "${FLIGHT_DESKTOP_PACKAGE:?Set FLIGHT_DESKTOP_PACKAGE to the extracted Flight desktop package}"
out=${1:?Give an output directory}
probes=test/harness/probes
expected=$probes/LimeFileWatcherProbe.expected
mkdir -p "$out/hl" "$out/cpp" "$out/watched"
status=0

node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" "$probes" LimeFileWatcherProbe "$out/hl" "" "$probes/lime-84.hxml"
(cd "$out/hl" && LD_LIBRARY_PATH="$PWD${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" "${FLIGHT_HL_RUNTIME:-hl}" app.hl "$out/watched") > "$out/hl.txt"
if diff -u "$expected" "$out/hl.txt"; then echo "PASS hl"; else echo "FAIL hl"; status=1; fi

node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" "$probes" LimeFileWatcherProbe "$out/cpp" "" "$probes/lime-84.hxml"
(cd "$out/cpp" && LD_LIBRARY_PATH="$PWD${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" ./LimeFileWatcherProbe "$out/watched") > "$out/cpp.txt"
if diff -u "$expected" "$out/cpp.txt"; then echo "PASS cpp"; else echo "FAIL cpp"; status=1; fi

exit $status
