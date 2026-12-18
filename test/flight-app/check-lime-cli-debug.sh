#!/bin/sh
# Builds a Lime project through the lime-flight CLI with -debug and checks that a null field
# write throws. Usage: check-lime-cli-debug.sh <flight desktop SDK> <hxp> <format> <hxcpp> [linux|hl]
# LIME_TOOLS_SUPPORT must name the pinned Lime 8.3.2 src directory, as for the suite runner.
set -eu
sdk=$1 hxp=$2 format=$3 hxcpp=$4 target=${5:-linux}
repo=$(cd "$(dirname "$0")/../.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# The registry sits directly above the project, so haxelib finds it before any .haxelib in a parent
# directory (haxelib prefers the nearest local repository to HAXELIB_PATH).
mkdir "$work/.haxelib"
for entry in "lime=$repo/lime" "flighthost=$repo/host" "flight=$sdk" "hxcpp=$hxcpp"; do
	mkdir "$work/.haxelib/${entry%%=*}"
	echo "${entry#*=}" > "$work/.haxelib/${entry%%=*}/.dev"
done
# lime-flight compiles its tools with -lib hxp:<version> and format:<version>, which a dev registration
# does not satisfy, so these two are registered as installed versions.
for entry in "hxp=$hxp=1.3.1" "format=$format=3.8.0"; do
	name=${entry%%=*} rest=${entry#*=}
	library=${rest%=*} required=${rest##*=}
	version=$(sed -n 's/.*"version" *: *"\([^"]*\)".*/\1/p' "$library/haxelib.json" | head -n 1)
	if [ "$version" != "$required" ]; then
		echo "FAIL $name at $library is version $version; lime-flight's tools need $name $required (lime/tools/FlightRunScript.hx)" >&2
		exit 1
	fi
	mkdir "$work/.haxelib/$name"
	ln -s "$library" "$work/.haxelib/$name/$(echo "$version" | tr . ,)"
	echo "$version" > "$work/.haxelib/$name/.current"
done
cp -R "$repo/test/flight-app/lime-cli-debug" "$work/project"
sed -i "s#<source path=\"..\" />#<source path=\"$repo/test/flight-app\" />#" "$work/project/project.xml"
cd "$work/project"
HAXELIB_PATH="$work/.haxelib" FLIGHT_DESKTOP_HAXELIB="$sdk" haxelib run lime build "$target" -debug -nocolor
hxml=$(find export -name debug.hxml | head -n 1)
grep -qx -- '-debug' "$hxml" || { echo "FAIL $hxml has no -debug"; exit 1; }
if [ "$target" = hl ]; then
	app=$(find export -name hlboot.dat -o -name '*.hl' | head -n 1)
	output=$(cd "$(dirname "$app")" && LD_LIBRARY_PATH=".${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" "${FLIGHT_HL_RUNTIME:-hl}" "$(basename "$app")")
else
	output=$(find export -path '*/bin/LimeCliDebug' -type f | head -n 1 | xargs -I{} sh -c '"{}"')
fi
echo "$output"
echo "$output" | grep -q "PASS Lime CLI debug build throws on null access"
