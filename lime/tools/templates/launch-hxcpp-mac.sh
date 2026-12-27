#!/bin/sh
set -eu
cd "$(dirname "$0")"
export DYLD_LIBRARY_PATH="$PWD${DYLD_LIBRARY_PATH:+:$DYLD_LIBRARY_PATH}"
exec "./$(basename "$0").bin" "$@"
