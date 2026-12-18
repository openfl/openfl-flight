#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/../../.."
. build/quimby-flight-08/gate-env.sh
out="$PWD/build-cache/proof-29972c0c/stock-angle"
CHROMIUM="$out/../product/test/harness/chromium-flight.sh"
export CHROMIUM_BINARY=/tmp/integration-chromium
pins="$PWD/../flight-08-wrap-evidence/pins"
export TMPDIR="$out/tmp" HXCPP_COMPILE_CACHE="${HXCPP_COMPILE_CACHE:-$out/hxcpp-cache}" HXCPP_COMPILE_THREADS="${HXCPP_COMPILE_THREADS:-2}"
mkdir -p "$TMPDIR" "$HXCPP_COMPILE_CACHE"
edition=$1
route=$2
case "$edition" in
  9.5.2) name=openfl-9.5.2; archive="$pins/$name-source.tar.gz";;
  *) name=openfl-9.6.0-dev-ca023f9; archive="$pins/$name.tar.gz";;
esac
mapfile -t projects < <(find "test/harness/openfl-suite/vendor/$name/tests" -mindepth 2 -maxdepth 2 -name project.xml -printf '%h\n' | sed 's|.*/||' | sort)
args=(--lime83 /tmp/integration-flight-hx/.haxelib/lime/8,3,2 --utest-archive "$pins/utest-1.13.2.zip" --openfl-archive "$archive" --library "hxp=$pins/hxp.zip" --library "format=$pins/format.zip" --library "hxcpp=$HXCPP_HAXELIB")
if [[ $edition == 9.6.0-dev && $route == stock-* ]]; then
 args+=(--lime84 "$pins/lime-8.4.0-rc.1-haxelib.zip")
 for dep in StageWebView-1.1.2 crossbyte-1.0.1 emitter-2.0.0-git native-desktop-1.2.2 native-ipc-1.0.0 wsproto-1.1.2; do
  args+=(--library "${dep%-[0-9]*}=$pins/$dep.zip")
 done
fi
if [[ $route == flight-* ]]; then
 sdk="$FLIGHT_DESKTOP_PACKAGE"
 case "$route" in *chromium|*esm) sdk="$FLIGHT_WEB_PACKAGE";; esac
 stock="stock-${route##*-}"
 if [[ $route == *esm ]]; then
  stock=stock-chromium
  args+=(--npm-reference "/tmp/integration-openfl-npm/openfl-9.5.2.tgz" --npm-package "$out/npm")
 fi
 baseline="$out/$edition-$stock"
 if [[ -f "$baseline-retry/results.json" ]]; then baseline="$baseline-retry"; fi
 args+=(--flight-sdk "$sdk" --flight-hx "$FLIGHT_HX_ROOT" --stock-results "$baseline/results.json")
fi
target="$out/$edition-$route"
if [[ -e "$target" ]]; then target="$target-retry"; fi
code=0
runner=run.py
if [[ $route == flight-lime-chromium ]]; then runner=browser.py; fi
python3 -u "build-cache/proof-29972c0c/stock-angle/runner/$runner" "$edition" "$route" "$target" "${projects[@]}" "${args[@]}" > "$target.log" 2>&1 || code=$?
printf '%s\n' "$code" > "$target.exit"
