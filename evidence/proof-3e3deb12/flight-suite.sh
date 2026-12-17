#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/../.."
cache="$PWD/build-cache/proof-3e3deb12"
stock="$PWD/build/proof-3e3deb12"
. build/quimby-flight-08/gate-env.sh
export PATH="/home/agent/.cargo/bin:$PATH" TMPDIR="$cache/tmp"
export CARGO_HOME="$cache/cargo-home" npm_config_cache="$cache/npm-cache" npm_config_offline=false
route=$1
pins="$PWD/../flight-08-wrap-evidence/pins"
projects=(bitmapdata displayobject errors eventdispatcher filters geom graphics renderer-dom shader stage stage3d tilemap)
extra=()
runtime=${route##*-}
case $route in
 flight-npm-esm)
  mapfile -t projects < <(find test/harness/openfl-suite/vendor/openfl-9.5.2/tests -mindepth 2 -maxdepth 2 -name project.xml -printf '%h\n' | sed 's|.*/||' | sort)
  runtime=chromium
  extra+=(--npm-reference /tmp/integration-openfl-npm/openfl-9.5.2.tgz --npm-package "$cache/npm-package")
  ;;
 flight-*-hl|flight-*-cpp)
  extra+=(--flight-sdk "$cache/desktop-sdk")
  if [[ $runtime == cpp ]]; then
    export HXCPP_COMPILE_CACHE="$cache/hxcpp-cache-$route"
  fi
  ;;
 *) exit 2 ;;
esac
python3 "$stock/runner/run.py" 9.5.2 "$route" "$cache/$route" "${projects[@]}" \
  --lime83 /tmp/integration-flight-hx/.haxelib/lime/8,3,2 --utest-archive "$pins/utest-1.13.2.zip" \
  --library "hxp=$pins/hxp.zip" --library "format=$pins/format.zip" --library "hxcpp=$HXCPP_HAXELIB" \
  --flight-hx "$cache/Flight-hx" --stock-results "$stock/stock-$runtime/results.json" \
  --chromium "$CHROMIUM" "${extra[@]}"
