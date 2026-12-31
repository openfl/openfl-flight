#!/bin/sh
# A Lime project with no icons, updated through lime-flight's tools: its favicon, icon.png, ApplicationMain.ico and
# icon.icns must be what stock Lime 8.4.0's tools write, Lime's default icon (test/fixtures/lime-8.4.0-default-icon.json).
# The html5 update runs first, on its own, as a first html5-only build: Lime's default icon needs no native build.
# lime-flight updates a desktop target only on that desktop, so the other desktops' icon files come from the same
# IconHelper calls compiled as the tools compile them (ToolIconFiles.hx).
# Usage: check-default-icon.sh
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
cat > "$work/project/project.xml" <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<project>
	<meta title="IconCapture" package="org.example.iconcapture" version="1.0.0" />
	<app main="Main" path="Export" file="IconCapture" />
	<source path="Source" />
	<haxelib name="lime" />
</project>
XML
echo 'class Main extends lime.app.Application {}' > "$work/project/Source/Main.hx"
cd "$work/project"
case $(uname -s) in
	Linux) host=linux ;;
	Darwin) host=mac ;;
	*) host="windows -cpp" ;;
esac
for target in html5 "$host"; do
	# shellcheck disable=SC2086
	HAXELIB_PATH="$work/.haxelib" haxelib run lime update $target -nocolor
done
tools="$repo/lime/tools"
haxe -cp "$repo/lime/src" -cp "$tools" -cp "$tools/support" -cp "$repo/test/flight-app" \
	-D lime=8.4.0 -D nocffi -D lime_flight_tools -main ToolIconFiles -neko "$work/icons.n"
mkdir -p Export/windows/obj Export/mac/bin/IconCapture.app/Contents/Resources
[ -f Export/windows/obj/ApplicationMain.ico ] && [ -f Export/mac/bin/IconCapture.app/Contents/Resources/icon.icns ] || \
	HAXELIB_PATH="$work/.haxelib" neko "$work/icons.n" "$repo/lime/templates/default/icon.svg" \
		"$work/ApplicationMain.ico" "$work/icon.icns"
[ -f Export/windows/obj/ApplicationMain.ico ] || cp "$work/ApplicationMain.ico" Export/windows/obj/
[ -f Export/mac/bin/IconCapture.app/Contents/Resources/icon.icns ] || cp "$work/icon.icns" Export/mac/bin/IconCapture.app/Contents/Resources/
grep -q '<link rel="shortcut icon" type="image/png" href="./favicon.png">' Export/html5/bin/index.html \
	|| { echo "FAIL the html5 page does not link its favicon"; exit 1; }
node "$repo/test/flight-app/default-icon.mjs" check Export
# A HashLink update writes the same icon.png as the C++ one checked above
if [ "$host" = linux ]; then
	HAXELIB_PATH="$work/.haxelib" haxelib run lime update linux -hl -nocolor
	cmp -s Export/hl/bin/icon.png Export/linux/bin/icon.png || { echo "FAIL the HashLink icon.png differs from the C++ one"; exit 1; }
	echo "PASS HashLink icon.png matches"
fi
