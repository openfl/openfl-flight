#!/bin/sh
# An html5 project whose icon is a custom SVG, updated through lime-flight's tools: its favicon must be drawn like
# stock Lime 8.4.0's (svg-favicon.mjs, against stock's favicon of the same SVG), without building or running a native
# program: the update must not start the image tool's native build or the Flight desktop package's.
# Usage: check-svg-favicon.sh
set -eu
repo=$(cd "$(dirname "$0")/../.." && pwd)
flight=$(haxelib libpath flight)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/.haxelib"
for entry in "lime=$repo/lime" "flight=$flight"; do
	mkdir "$work/.haxelib/${entry%%=*}"
	echo "${entry#*=}" > "$work/.haxelib/${entry%%=*}/.dev"
done
mkdir -p "$work/project/Source"
cp "$repo/test/flight-app/svg-icon/icon.svg" "$work/project/"
cat > "$work/project/project.xml" <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<project>
	<meta title="SvgIcon" package="org.example.svgicon" version="1.0.0" />
	<app main="Main" path="Export" file="SvgIcon" />
	<source path="Source" />
	<haxelib name="lime" />
	<icon path="icon.svg" />
</project>
XML
echo 'class Main extends lime.app.Application {}' > "$work/project/Source/Main.hx"
cd "$work/project"
HAXELIB_PATH="$work/.haxelib" haxelib run lime update html5 -nocolor > "$work/update.log" 2>&1 \
	|| { cat "$work/update.log"; echo "FAIL lime update html5"; exit 1; }
if grep -q "Building lime-flight's image tool\|Building Flight's library\|Flight desktop package" "$work/update.log"; then
	cat "$work/update.log"
	echo "FAIL the html5 update started a native build for its icon"
	exit 1
fi
grep -q '<link rel="shortcut icon" type="image/png" href="./favicon.png">' Export/html5/bin/index.html \
	|| { echo "FAIL the html5 page does not link its favicon"; exit 1; }
node "$repo/test/flight-app/svg-favicon.mjs" check Export
