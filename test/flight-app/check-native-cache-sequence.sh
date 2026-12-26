#!/bin/sh
# One application built again and again through the lime tools, as a user rebuilds it: HashLink, hxcpp, then both
# again, against the one cached Flight desktop package (lime/.native). After each build the cache must still match its
# artifact manifest and stay read-only. Staging once hard-linked the cache into the application, and the next build's
# update step copied the package's flight.hdll over that link, emptying the cache for every build
# (integration-d912a419).
# Usage: check-native-cache-sequence.sh <openfl haxelib directory> <hxcpp>
set -eu
openfl=$1 hxcpp=$2
repo=$(cd "$(dirname "$0")/../.." && pwd)
flight=$(haxelib libpath flight)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/.haxelib"
for entry in "openfl=$openfl" "lime=$repo/lime" "flight=$flight" "hxcpp=$hxcpp"; do
	mkdir "$work/.haxelib/${entry%%=*}"
	echo "${entry#*=}" > "$work/.haxelib/${entry%%=*}/.dev"
done
cp -R "$repo/test/flight-app/stock-openfl-tools" "$work/project"
cd "$work/project"
check_cache() {
	# --cached-only fails when the cached package no longer matches its manifest, and builds nothing
	package=$(node "$repo/lime/tools/flight/flight-native.mjs" --hashlink --cached-only) || { echo "FAIL the cached Flight package changed after $1"; exit 1; }
	writable=$(find "$package" -type f -perm /222 | head -n 1)
	[ -z "$writable" ] || { echo "FAIL $writable in the cached Flight package is writable after $1"; exit 1; }
	for library in export/hl/bin/flight.hdll export/hl/obj/flight.hdll; do
		[ -f "$library" ] || continue
		[ "$(stat -c %i "$library")" != "$(stat -c %i "$package/ndll/Linux64/flight.hdll")" ] || { echo "FAIL $library is the cached file itself after $1"; exit 1; }
	done
	echo "cache unchanged after $1"
}
for step in hl cpp hl-again cpp-again; do
	case $step in
		hl*) HAXELIB_PATH="$work/.haxelib" haxelib run lime build linux -hl -nocolor ;;
		cpp*) HAXELIB_PATH="$work/.haxelib" haxelib run lime build linux -nocolor ;;
	esac
	check_cache "$step"
done
echo "PASS one application built four times (HashLink, hxcpp, twice) leaves the cached Flight package unchanged"
