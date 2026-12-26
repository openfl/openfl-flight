#!/bin/sh
# Builds the FileWatcher probes for HashLink and hxcpp with Lime 8.4's defines and runs them:
# - LimeFileWatcherProbe, the lifecycle probe (directory events, remove and re-add), which prints a PASS line;
# - LimeFileWatcher84Probe, 8.4's native handle and dispose(), compared with LimeFileWatcher84Probe.expected.
# Takes the gate's environment: FLIGHT_DESKTOP_PACKAGE (the extracted Flight desktop package), FLIGHT_HL_RUNTIME
# (defaults to hl) and the hxcpp toolchain. Run it from the repository root, with an output directory:
#   sh test/harness/probes/run-lime-filewatcher-probe.sh <out>
set -eu
: "${FLIGHT_DESKTOP_PACKAGE:?Set FLIGHT_DESKTOP_PACKAGE to the extracted Flight desktop package}"
out=${1:?Give an output directory}
case "$out" in /*) ;; *) out="$PWD/$out" ;; esac
probes=test/harness/probes
status=0

run() # probe target
{
  dir="$out/$1/$2"
  watched="$out/$1/$2-watched"
  rm -rf "$watched"
  mkdir -p "$dir" "$watched"
  node lime/tools/flight/build-flight-app.mjs "$2" "$FLIGHT_DESKTOP_PACKAGE" "$probes" "$1" "$dir" "" "$probes/lime-84.hxml"
  if [ "$2" = hl ]; then
    (cd "$dir" && LD_LIBRARY_PATH="$PWD${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" "${FLIGHT_HL_RUNTIME:-hl}" app.hl "$watched") > "$dir.txt" 2>&1 || true
  else
    (cd "$dir" && LD_LIBRARY_PATH="$PWD${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" "./$1" "$watched") > "$dir.txt" 2>&1 || true
  fi
}

for target in hl cpp; do
  run LimeFileWatcherProbe $target
  if grep -q "^PASS Lime FileWatcher lifecycle and directory events$" "$out/LimeFileWatcherProbe/$target.txt"; then
    echo "PASS LimeFileWatcherProbe $target"
  else
    echo "FAIL LimeFileWatcherProbe $target"; cat "$out/LimeFileWatcherProbe/$target.txt"; status=1
  fi
  run LimeFileWatcher84Probe $target
  if diff -u "$probes/LimeFileWatcher84Probe.expected" "$out/LimeFileWatcher84Probe/$target.txt"; then
    echo "PASS LimeFileWatcher84Probe $target"
  else
    echo "FAIL LimeFileWatcher84Probe $target"; status=1
  fi
done

exit $status
