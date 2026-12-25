#!/bin/sh
# Runs Lime 8.4.0-rc.1's tools tests (vendor/lime-8.4.0-rc.1/tests/tools) against lime-flight's tools:
# lime/src/lime/tools and the command-line tools in lime/tools, built as lime/tools/FlightRunScript.hx
# builds them (nocffi, lime=8.4.0-rc.1, lime-flight's own src and flighthost's, and the hxp and format modules
# carried in lime/tools/support).
#
#   LIME_84_SOURCE=<Lime 8.4.0-rc.1 checkout or release> \
#     sh test/harness/lime/check-tools.sh <work directory>
#
# Needs haxe, neko, and the utest, format and hxp haxelibs (the tests use format and hxp themselves). LIME_84_SOURCE supplies only its templates
# folder, which lime-flight does not ship. The exit code is the tests' own: 0 when every test passes.
set -eu
work=${1:?usage: check-tools.sh <work directory>}
: "${LIME_84_SOURCE:?set LIME_84_SOURCE to a Lime 8.4.0-rc.1 checkout or release, for its templates folder}"
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../../.." && pwd)
tests="$here/vendor/lime-8.4.0-rc.1/tests"
mkdir -p "$work"
work=$(cd "$work" && pwd)
root="$work/lime-root"
rm -rf -- "$root"
mkdir -p "$root/tests/tools/bin"
for name in haxelib.json src tools run.n extraParams.hxml; do ln -s "$repo/lime/$name" "$root/$name"; done
ln -s "$LIME_84_SOURCE/templates" "$root/templates"
ln -s "$tests/tools/fixtures" "$root/tests/tools/fixtures"
ln -s "$tests/unit" "$root/tests/unit"
export LIME_TOOLS_TESTS_ROOT="$root"
cd "$tests/tools"
haxe -main ToolsTestMain -neko "$root/tests/tools/bin/tools-tests.n" -D lime -D lime=8.4.0-rc.1 -D nocffi -D lime_flight_tools \
	-cp src -cp "$repo/lime/src" -cp "$repo/host/src" -cp "$repo/lime/tools" -cp "$repo/lime/tools/platforms" \
	-cp "$repo/lime/tools/classpath" -cp "$repo/lime/tools/support" -cp "$here/tools-tests" -lib format -lib hxp -lib utest
exec neko "$root/tests/tools/bin/tools-tests.n"
