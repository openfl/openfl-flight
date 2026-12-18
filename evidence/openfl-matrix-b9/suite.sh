#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/../.."
s="$PWD/build-cache/proof-b9"
pushd "$BQ_REPO" > /dev/null
. build/quimby-flight-08/gate-env.sh
popd > /dev/null
edition=$1
route=$2
runtime=${route##*-}
if [[ $route == *esm ]]; then runtime=chromium; fi
export TMPDIR="$(cd .. && pwd)/tmp-tests" CHROMIUM_BINARY=/tmp/integration-chromium
export npm_config_cache="$s/npm-cache" npm_config_offline=true
export HXCPP_COMPILE_THREADS=3
pins="$BQ_REPO/../flight-08-wrap-evidence/pins"
name=openfl-9.5.2
archive="$pins/$name-source.tar.gz"
if [[ $edition == 9.6.0-dev ]]; then
 name=openfl-9.6.0-dev-ca023f9
 archive="$pins/$name.tar.gz"
fi
mapfile -t projects < <(find "test/harness/openfl-suite/vendor/$name/tests" -mindepth 2 -maxdepth 2 -name project.xml -printf '%h\n' | sed 's|.*/||' | sort)
args=(--lime83 /tmp/integration-flight-hx/.haxelib/lime/8,3,2 --utest-archive "$pins/utest-1.13.2.zip"
 --library "hxp=$pins/hxp.zip" --library "format=$pins/format.zip" --library "hxcpp=$HXCPP_HAXELIB")
if [[ $runtime == chromium ]]; then args+=(--chromium "$PWD/test/harness/chromium-flight.sh"); fi
if [[ $runtime == cpp ]]; then
 if [[ $route == stock-cpp ]]; then
  export HXCPP_COMPILE_CACHE="$BQ_REPO/build-cache/proof-29972c0c/stock-rerun/hxcpp-cache"
 else
  export HXCPP_COMPILE_CACHE="$s/hxcpp-cache-$route"
 fi
fi
if [[ $route == stock-* || $route == flight-lime-chromium ]]; then args+=(--openfl-archive "$archive"); fi
if [[ $edition == 9.6.0-dev && $route == stock-* ]]; then
 args+=(--lime84 "$pins/lime-8.4.0-rc.1-haxelib.zip")
 for dep in StageWebView-1.1.2 crossbyte-1.0.1 emitter-2.0.0-git native-desktop-1.2.2 native-ipc-1.0.0 wsproto-1.1.2; do
  args+=(--library "${dep%-[0-9]*}=$pins/$dep.zip")
 done
fi
if [[ $route == flight-* ]]; then
 sdk="$s/desktop-sdk"
 if [[ $runtime == chromium ]]; then sdk="$s/Flight-hx"; fi
 args+=(--flight-sdk "$sdk" --flight-hx "$s/Flight-hx" --stock-results "$s/full-matrix/stock/$edition-stock-$runtime.json")
fi
if [[ $route == flight-npm-esm ]]; then
 args+=(--npm-reference /tmp/integration-openfl-npm/openfl-9.5.2.tgz --npm-package "$s/npm-package")
fi
python3 -u "$s/runner/full.py" "$edition" "$route" "$s/full-matrix/$edition-$route" "${projects[@]}" "${args[@]}"
