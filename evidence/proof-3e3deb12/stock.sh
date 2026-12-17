#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/../.."
p="$PWD/build/proof-3e3deb12"
. build/quimby-flight-08/gate-env.sh
export TMPDIR="$p/tmp" HXCPP_COMPILE_CACHE="$p/hxcpp-cache"
pins="$PWD/../flight-08-wrap-evidence/pins"
route=$1
shift
if [[ $# == 0 ]]; then
  mapfile -t projects < <(find test/harness/openfl-suite/vendor/openfl-9.5.2/tests -mindepth 2 -maxdepth 2 -name project.xml -printf '%h\n' | sed 's|.*/||' | sort)
  set -- "${projects[@]}"
fi
python3 "$p/runner/run.py" 9.5.2 "$route" "$p/$route" "$@" --lime83 /tmp/integration-flight-hx/.haxelib/lime/8,3,2 --openfl-archive "$pins/openfl-9.5.2-source.tar.gz" --utest-archive "$pins/utest-1.13.2.zip" --library "hxp=$pins/hxp.zip" --library "format=$pins/format.zip" --library "hxcpp=$HXCPP_HAXELIB" --chromium "$CHROMIUM"
