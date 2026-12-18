#!/bin/sh
# Builds a Lime project through the lime-flight CLI with -debug and checks that a null field
# write throws. Usage: check-lime-cli-debug.sh <flight desktop SDK> <hxp> <format> <hxcpp> [linux|hl]
# LIME_TOOLS_SUPPORT must name the pinned Lime 8.3.2 src directory, as for the suite runner.
set -eu
sdk=$1 hxp=$2 format=$3 hxcpp=$4 target=${5:-linux}
repo=$(cd "$(dirname "$0")/../.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/haxelib"
for entry in "lime=$repo/lime" "flighthost=$repo/host" "flight=$sdk" "hxp=$hxp" "format=$format" "hxcpp=$hxcpp"; do
	mkdir "$work/haxelib/${entry%%=*}"
	echo "${entry#*=}" > "$work/haxelib/${entry%%=*}/.dev"
done
cp -R "$repo/test/flight-app/lime-cli-debug" "$work/project"
sed -i "s#<source path=\"..\" />#<source path=\"$repo/test/flight-app\" />#" "$work/project/project.xml"
cd "$work/project"
HAXELIB_PATH="$work/haxelib" FLIGHT_DESKTOP_HAXELIB="$sdk" haxelib run lime build "$target" -debug -nocolor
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
