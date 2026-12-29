#!/bin/bash
# An application build has lime-openalsoft and not lime-openal, and Lime's OpenAL Soft API compiles and answers in it:
# test/openalsoft-define/run.sh <hl|cpp>, from the repository root. Output in OPENALSOFT_DEFINE_OUT, or
# build/test/openalsoft-define-<target>. Built by lime's app builder with lime-flight's own Flight binary.
set -euo pipefail
target=${1:?usage: test/openalsoft-define/run.sh <hl|cpp>}
case "$target" in hl | cpp) ;; *) echo "Unknown target $target" >&2; exit 2 ;; esac
out=${OPENALSOFT_DEFINE_OUT:-$PWD/build/test/openalsoft-define-$target}
package=${FLIGHT_DESKTOP_PACKAGE:-$(node lime/tools/flight/flight-native.mjs --hashlink)}
mkdir -p "$out"
node lime/tools/flight/build-flight-app.mjs "$target" "$package" test/openalsoft-define/src OpenALSoftDefineProbe "$out"
export SDL_AUDIO_DRIVER=${SDL_AUDIO_DRIVER:-dummy}
if [ "$target" = hl ]; then
	runtime=${FLIGHT_HL_RUNTIME:-$(node lime/tools/flight/hashlink-runtime.mjs)/hl}
	LD_LIBRARY_PATH="$out${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" timeout 120 "$runtime" "$out/app.hl"
else
	timeout 120 "$out/OpenALSoftDefineProbe"
fi
