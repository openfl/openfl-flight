#!/bin/sh
set -eu
cd "$(dirname "$0")"
export LD_LIBRARY_PATH="$PWD${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
runtime="${FLIGHT_HL_RUNTIME:-hl}"
runtime="$(command -v "$runtime" || printf '%s' "$runtime")"
# HashLink reads Sys.executablePath() from $_, which sh does not set for the program it runs, so a copy of the
# application started with Sys.executablePath() would otherwise run whatever command started this script
export _="$runtime"
exec "$runtime" app.hl "$@"
