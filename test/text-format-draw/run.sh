#!/bin/bash
# BitmapData.draw of a text field draws the formats just set on it (TextField's deferred format sync):
# test/text-format-draw/run.sh <hl|cpp>, from the repository root. Output in TEXT_FORMAT_DRAW_OUT, or
# build/test/text-format-draw-<target>. Built by lime's app builder with lime-flight's own Flight binary.
set -euo pipefail
target=${1:?usage: test/text-format-draw/run.sh <hl|cpp>}
case "$target" in hl | cpp) ;; *) echo "Unknown target $target" >&2; exit 2 ;; esac
out=${TEXT_FORMAT_DRAW_OUT:-$PWD/build/test/text-format-draw-$target}
package=${FLIGHT_DESKTOP_PACKAGE:-$(node lime/tools/flight/flight-native.mjs --hashlink)}
mkdir -p "$out"
node lime/tools/flight/build-flight-app.mjs "$target" "$package" test/text-format-draw/src TextFormatDrawProbe "$out"
if [ "$target" = hl ]; then
	runtime=${FLIGHT_HL_RUNTIME:-$(node lime/tools/flight/hashlink-runtime.mjs)/hl}
	LD_LIBRARY_PATH="$out${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" timeout 120 ${TEXT_FORMAT_DRAW_DISPLAY:-xvfb-run -a} "$runtime" "$out/app.hl"
else
	timeout 120 ${TEXT_FORMAT_DRAW_DISPLAY:-xvfb-run -a} "$out/TextFormatDrawProbe"
fi
