#!/bin/bash
# OpenFL 9.6.0's own utest suite on one Flight route, every project, gated against the committed stock results:
#   test/harness/openfl-suite/gate-suite.sh <route> <output> [project ...]
# Routes and the stock run each pairs with (recorded by this runner on the stock route, regenerated only on a re-pin):
#   flight-sdl-hl          stock/9.6.0-stock-hl.json
#   flight-sdl-cpp         stock/9.6.0-stock-cpp.json
#   flight-chromium        stock/9.6.0-stock-chromium.json
#   flight-lime-chromium   stock/9.6.0-stock-chromium.json (stock OpenFL 9.6.0 over lime-flight)
#   flight-npm-esm         stock/9.5.3-stock-chromium.json, on the 9.5.3 suite (needs OPENFL_FLIGHT_NPM, the built npm
#                          package): the npm route stays on the published 9.5.2 package until openfl-js publishes 9.6.0
# Inputs: SUITE_PINS, a directory holding the archives test/harness/vendored-sources.json pins for the suite
# (lime-8.4.0-haxelib.zip, openfl-9.6.0-source.tar.gz, utest-1.13.2.zip, hxp.zip, format.zip, openfl-9.5.2.tgz), each
# checked against its hash; FLIGHT_HX_ROOT, the flight-hx clone registered as flight; CHROMIUM for browser routes.
# hxcpp is the registered one. The runner exits non-zero on a stock-passing case that fails or reports nothing,
# unless internal-tests.json or flash-divergences.json records it.
set -euo pipefail
cd "$(dirname "$0")/../../.."
route=${1:?usage: gate-suite.sh <route> <output> [project ...]}
output=${2:?output directory}
shift 2
: "${SUITE_PINS:?Set SUITE_PINS to the directory of pinned OpenFL suite archives}" "${FLIGHT_HX_ROOT:?}"
here=test/harness/openfl-suite
case "$route" in
	flight-sdl-hl) stock=stock-hl ;;
	flight-sdl-cpp) stock=stock-cpp ;;
	flight-chromium | flight-lime-chromium | flight-npm-esm) stock=stock-chromium ;;
	*) echo "Unknown route $route" >&2; exit 2 ;;
esac
edition=9.6.0
if [ "$route" = flight-npm-esm ]; then edition=9.5.3; fi
projects=("$@")
if [ ${#projects[@]} -eq 0 ]; then
	mapfile -t projects < <(find "$here/vendor/openfl-$edition/tests" -mindepth 2 -maxdepth 2 -name project.xml -printf '%h\n' \
		| sed 's|.*/||' | sort)
fi
args=(--lime84 "$SUITE_PINS/lime-8.4.0-haxelib.zip" --utest-archive "$SUITE_PINS/utest-1.13.2.zip"
	--library "hxp=$SUITE_PINS/hxp.zip" --library "format=$SUITE_PINS/format.zip"
	--library "hxcpp=$(haxelib libpath hxcpp)" --flight-hx "$FLIGHT_HX_ROOT"
	--stock-results "$here/stock/$edition-$stock.json")
case "$route" in
	flight-lime-chromium) args+=(--openfl-archive "$SUITE_PINS/openfl-9.6.0-source.tar.gz") ;;
	flight-npm-esm)
		: "${OPENFL_FLIGHT_NPM:?Set OPENFL_FLIGHT_NPM to the built npm package}"
		args+=(--npm-reference "$SUITE_PINS/openfl-9.5.2.tgz" --npm-package "$OPENFL_FLIGHT_NPM") ;;
esac
case "$route" in *chromium | *npm-esm) args+=(--chromium "${CHROMIUM:-chromium}") ;; esac
rm -rf "$output"
python3 "$here/run.py" "$edition" "$route" "$output" "${projects[@]}" "${args[@]}"
