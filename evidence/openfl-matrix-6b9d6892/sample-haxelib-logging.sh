#!/usr/bin/env bash
set -o pipefail
export HXCPP_COMPILE_THREADS=6
if [[ $1 == run && $2 == lime && $3 == build ]]; then
  relative=${PWD#*/test/openfl-samples/}
  mkdir -p "$QUIMBY_SAMPLE_LOGS/$4/$relative"
  "$QUIMBY_REAL_HAXELIB" "$@" 2>&1 | tee "$QUIMBY_SAMPLE_LOGS/$4/$relative/build.log"
else
  exec "$QUIMBY_REAL_HAXELIB" "$@"
fi
