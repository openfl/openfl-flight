#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/../.."
p="$PWD/build-cache/proof-3e3deb12"
s="$PWD/build/proof-3e3deb12"
. build/quimby-flight-08/gate-env.sh
export FLIGHT_WEB_PACKAGE="$p/Flight-hx" FLIGHT_HX_ROOT="$p/Flight-hx" TMPDIR="$p/lime-browser-tmp"
export npm_config_cache="$p/npm-cache" npm_config_offline=false
pins="$PWD/../flight-08-wrap-evidence/pins"
lime83=/tmp/integration-flight-hx/.haxelib/lime/8,3,2
case $1 in
 upstream)
   mapfile -t projects < <(find test/harness/openfl-suite/vendor/openfl-9.5.2/tests -mindepth 2 -maxdepth 2 -name project.xml -printf '%h\n' | sed 's|.*/||' | sort)
   python3 "$s/runner/browser.py" 9.5.2 flight-lime-chromium "$p/lime-browser-upstream" "${projects[@]}" \
       --lime83 "$lime83" --openfl-archive "$pins/openfl-9.5.2-source.tar.gz" \
       --utest-archive "$pins/utest-1.13.2.zip" --library "hxp=$pins/hxp.zip" --library "format=$pins/format.zip" \
       --library "hxcpp=$HXCPP_HAXELIB" --chromium "$CHROMIUM" --flight-sdk "$FLIGHT_WEB_PACKAGE" \
       --flight-hx "$FLIGHT_HX_ROOT" --stock-results "$s/stock-chromium/results.json"
   ;;
 demos)
   export LIME83_BASELINE_RESULTS="$r/lime83-stock-chromium-baseline.json"
   node "$r/limeflight-stock-flixel-runner/scripts/check-haxeflixel.mjs" \
       "$pins/haxeflixel.tar.gz" "$pins/haxeflixel-demos.tar.gz" "$lime83" \
       "$PWD/../lime-reference-work.6RgGPL/openfl" "$PWD/lime-flight" "$p/lime-browser-demos" html5 --expanded
   ;;
esac
