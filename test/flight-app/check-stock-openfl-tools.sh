#!/bin/sh
# Stock OpenFL 9.6.0 built by lime-flight's tools, as a stock OpenFL user over lime-flight builds it: the generated
# entry code must compile against stock OpenFL (no openfl-flight internals) on HTML5 and native, and the document must
# reach the stage, and lime test html5 serves the page with no other haxelib installed. Given openfl-flight's own
# openfl directory instead, it builds openfl-flight the same way, through its include.xml.
# Usage: check-stock-openfl-tools.sh <openfl 9.6.0 haxelib directory: stock, or this repo's openfl> <html5|hl|cpp> [hxcpp]
set -eu
openfl=$1 target=$2 hxcpp=${3:-}
repo=$(cd "$(dirname "$0")/../.." && pwd)
flight=$(haxelib libpath flight)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/.haxelib"
for entry in "openfl=$openfl" "lime=$repo/lime" "flight=$flight" ${hxcpp:+"hxcpp=$hxcpp"}; do
	mkdir "$work/.haxelib/${entry%%=*}"
	echo "${entry#*=}" > "$work/.haxelib/${entry%%=*}/.dev"
done
grep -q '"version": *"9.6.0"' "$openfl/haxelib.json" || { echo "FAIL $openfl is not OpenFL 9.6.0"; exit 1; }
grep -q '"name": *"openfl"' "$openfl/haxelib.json" || { echo "FAIL $openfl is not the openfl haxelib"; exit 1; }
cp -R "$repo/test/flight-app/stock-openfl-tools" "$work/project"
cd "$work/project"
case $target in
	html5)
		# lime test html5 builds and serves the page itself, as Lime 8.4's tools do with no other haxelib installed
		HAXELIB_PATH="$work/.haxelib" haxelib run lime test html5 -nolaunch -nocolor > "$work/serve.log" 2>&1 &
		server=$!
		trap 'kill $server 2>/dev/null; rm -rf "$work"' EXIT
		url=
		for _ in $(seq 1 600); do
			url=$(grep -o 'http://[0-9a-zA-Z.:]*' "$work/serve.log" | head -n 1 || true)
			if [ -n "$url" ] || ! kill -0 $server 2>/dev/null; then break; fi
			sleep 1
		done
		[ -n "$url" ] || { cat "$work/serve.log"; echo "FAIL lime test html5 did not serve the page"; exit 1; }
		echo "lime test html5 serves $url"
		node "$repo/test/display-smoke/check-browser.mjs" "$url/index.html" --stock-openfl-tools ;;
	hl | cpp)
		if [ "$target" = hl ]; then HAXELIB_PATH="$work/.haxelib" haxelib run lime build linux -hl -nocolor
		else HAXELIB_PATH="$work/.haxelib" haxelib run lime build linux -nocolor; fi
		# From the application's folder, as lime run starts it: a HashLink build is HashLink's hl, which runs the
		# hlboot.dat in the folder it starts in, as in stock Lime
		app=$(find "$PWD/export" -path '*/bin/StockOpenFLTools' -type f | head -n 1)
		(cd "$(dirname "$app")" && xvfb-run -a ./StockOpenFLTools) ;;
	*) echo "Unknown target $target"; exit 1 ;;
esac
