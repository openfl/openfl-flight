#!/bin/sh
set -eu

mode="$1"
out="$2"
root=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
mkdir -p "$out"
out=$(CDPATH= cd -- "$out" && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
if [ "$mode" = native ]; then
  hxcpp=$(haxelib libpath hxcpp)
fi
cd "$scratch"
haxelib newrepo
if [ "$(CDPATH= cd -- "$(haxelib config)" && pwd -P)" != "$(pwd -P)/.haxelib" ]; then
  echo "Could not isolate the consumer haxelib repository" >&2
  exit 1
fi
haxelib dev openfl-flight "$root"
font="$root/assets/fonts/NotoSerif-Regular.ttf"

case "$mode" in
  web)
    haxelib dev flight "$FLIGHT_WEB_PACKAGE"
    mkdir -p "$out/assets"
    cp "$font" "$out/assets/"
    printf '%s\n' '<!doctype html><body><script type="module" src="./app.mjs"></script></body>' > "$out/index.html"
    haxe -lib flight -lib openfl-flight -cp "$root/test/flight-app" -main ConsumerWrapSmoke -D html5 -D flight_esm -dce full -js "$out/app.mjs"
    node "$root/test/flight-app/check-web.mjs" "$out" --consumer-wrap
    ;;
  native)
    haxelib dev flight "$FLIGHT_DESKTOP_PACKAGE"
    haxelib dev hxcpp "$hxcpp"
    mkdir -p "$out/hl" "$out/cpp"
    haxe -lib flight -lib openfl-flight -cp "$root/test/flight-app" -main ConsumerWrapSmoke -D desktop -dce full -hl "$out/hl/app.hl"
    haxe -lib flight -lib openfl-flight -cp "$root/test/flight-app" -main ConsumerWrapSmoke -D desktop -dce full -cpp "$out/cpp"
    LD_LIBRARY_PATH="$out/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/hl/app.hl" "$font"
    xvfb-run -a "$out/cpp/ConsumerWrapSmoke" "$font"
    ;;
  *)
    echo "Usage: $0 web|native output-directory" >&2
    exit 2
    ;;
esac
