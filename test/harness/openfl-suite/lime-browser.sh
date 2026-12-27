#!/usr/bin/env bash
# Stock OpenFL 9.5.3 over lime-flight in Chromium, the parity gate for the Lime facade.
#
#   lime-browser.sh upstream <output> [project ...]   the unchanged OpenFL 9.5.3 suite (all projects by default)
#   lime-browser.sh demos <output>                    the HaxeFlixel demos, paired with stock Lime 8.4.0
#
# Inputs, all pinned in test/harness/vendored-sources.json:
#   SUITE_LIME84           stock Lime 8.4.0 release zip, beside its pinned dependency zips
#   SUITE_PINS             directory holding openfl-9.5.3-source.tar.gz, utest-1.13.2.zip and hxp/format libraries
#                          (SUITE_HXP and SUITE_FORMAT override the library paths)
#   SUITE_HXCPP            hxcpp haxelib
#   FLIGHT_WEB_PACKAGE     Flight web package; FLIGHT_HX_ROOT the matching clean Flight-hx checkout
#   CHROMIUM               Chromium executable or wrapper that can create a WebGL2 context
#   STOCK_CHROMIUM_RESULTS results.json of the paired 9.5.3 stock-chromium run (upstream mode)
#   HAXEFLIXEL_ARCHIVE, HAXEFLIXEL_DEMOS_ARCHIVE, OPENFL_SOURCE (extracted OpenFL 9.5.3 haxelib) for demos mode
set -euo pipefail
cd "$(dirname "$0")/../../.."
mode=${1:?upstream or demos}
output=${2:?output directory}
shift 2
: "${SUITE_LIME84:?}" "${FLIGHT_WEB_PACKAGE:?}" "${FLIGHT_HX_ROOT:?}" "${CHROMIUM:?}"
case $mode in
	upstream)
		: "${SUITE_PINS:?}" "${SUITE_HXCPP:?}" "${STOCK_CHROMIUM_RESULTS:?}"
		projects=("$@")
		if [ ${#projects[@]} -eq 0 ]; then
			mapfile -t projects < <(find test/harness/openfl-suite/vendor/openfl-9.5.3/tests -mindepth 2 -maxdepth 2 \
				-name project.xml -printf '%h\n' | sed 's|.*/||' | sort)
		fi
		python3 test/harness/openfl-suite/run.py 9.5.3 flight-lime-chromium "$output" "${projects[@]}" \
			--lime84 "$SUITE_LIME84" --openfl-archive "$SUITE_PINS/openfl-9.5.3-source.tar.gz" \
			--utest-archive "$SUITE_PINS/utest-1.13.2.zip" \
			--library "hxp=${SUITE_HXP:-$SUITE_PINS/hxp.zip}" --library "format=${SUITE_FORMAT:-$SUITE_PINS/format.zip}" \
			--library "hxcpp=$SUITE_HXCPP" --chromium "$CHROMIUM" --flight-sdk "$FLIGHT_WEB_PACKAGE" \
			--flight-hx "$FLIGHT_HX_ROOT" --stock-results "$STOCK_CHROMIUM_RESULTS"
		;;
	demos)
		: "${HAXEFLIXEL_ARCHIVE:?}" "${HAXEFLIXEL_DEMOS_ARCHIVE:?}" "${OPENFL_SOURCE:?}"
		HAXEFLIXEL_CANDIDATE=stock-openfl node scripts/check-haxeflixel.mjs "$HAXEFLIXEL_ARCHIVE" \
			"$HAXEFLIXEL_DEMOS_ARCHIVE" "$SUITE_LIME84" "$OPENFL_SOURCE" "$FLIGHT_WEB_PACKAGE" "$output" html5 --expanded
		;;
	*)
		echo "Unknown mode $mode" >&2
		exit 2
		;;
esac
