#!/bin/sh
# A minimal OpenFL project with assets, built natively through lime-flight's tools: what openfl.utils.Assets.list() and
# lime.utils.Assets.list() give, as stock OpenFL registers its libraries with Lime's Assets, and what its manifest/default.json lists must be what stock OpenFL 9.5.3 with Lime 8.4.0 gives (test/fixtures/lime-8.4.0-asset-list.json).
# Flight's own runtime files, which flight-hx declares as assets, must not appear in either.
# Usage: check-asset-list.sh                       compare lime-flight with the fixture
#        check-asset-list.sh capture <registry>    record the fixture from a haxelib registry holding stock OpenFL 9.5.3
#                                                  and Lime 8.4.0
set -eu
repo=$(cd "$(dirname "$0")/../.." && pwd)
fixture="$repo/test/fixtures/lime-8.4.0-asset-list.json"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
if [ "${1:-}" = capture ]; then
	registry=$2
else
	registry="$work/.haxelib"
	mkdir "$registry"
	for entry in "openfl=$repo/openfl" "lime=$repo/lime" "flight=$(haxelib libpath flight)"; do
		mkdir "$registry/${entry%%=*}"
		echo "${entry#*=}" > "$registry/${entry%%=*}/.dev"
	done
fi
mkdir -p "$work/project/Source" "$work/project/Assets/nested"
cat > "$work/project/project.xml" <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<project>
	<meta title="AssetList" package="org.example.assetlist" version="1.0.0" />
	<app main="Main" path="Export" file="AssetList" />
	<source path="Source" />
	<haxelib name="openfl" />
	<assets path="Assets" rename="assets" exclude="embedded.txt" />
	<assets path="Assets/embedded.txt" rename="embedded.txt" embed="true" />
</project>
XML
echo hello > "$work/project/Assets/hello.txt"
echo nested > "$work/project/Assets/nested/data.txt"
echo embedded > "$work/project/Assets/embedded.txt"
cat > "$work/project/Source/Main.hx" <<'HX'
class Main extends openfl.display.Sprite
{
	public function new()
	{
		super();
		final list = openfl.utils.Assets.list();
		list.sort(Reflect.compare);
		final limeList = lime.utils.Assets.list();
		limeList.sort(Reflect.compare);
		final path = haxe.io.Path.join([lime.system.System.applicationDirectory, "manifest", "default.json"]);
		final manifest:Array<String> = [];
		if (sys.FileSystem.exists(path))
		{
			for (asset in lime.utils.AssetManifest.fromFile(path).assets) manifest.push(asset.id);
			manifest.sort(Reflect.compare);
		}
		Sys.println("ASSET-LIST " + haxe.Json.stringify({list: list, limeList: limeList, manifestFile: sys.FileSystem.exists(path), manifest: manifest}));
		lime.system.System.exit(0);
	}
}
HX
cd "$work/project"
HAXELIB_PATH="$registry" haxelib run lime build linux -hl -nocolor > "$work/build.log" 2>&1 || { tail -20 "$work/build.log"; exit 1; }
chmod +x Export/hl/bin/AssetList Export/hl/bin/hl 2>/dev/null || true
result=$(cd Export/hl/bin && SDL_AUDIODRIVER=dummy xvfb-run -a ./AssetList 2>&1 | sed -n 's/^.*ASSET-LIST //p')
[ -n "$result" ] || { echo "FAIL the application printed no asset list"; exit 1; }
if [ "${1:-}" = capture ]; then
	echo "$result" | python3 -c 'import json,sys; json.dump(json.load(sys.stdin), sys.stdout, indent=2); print()' > "$fixture"
	echo "Captured $fixture"
	exit 0
fi
expected=$(python3 -c 'import json,sys; print(json.dumps(json.load(open(sys.argv[1])), sort_keys=True))' "$fixture")
actual=$(echo "$result" | python3 -c 'import json,sys; print(json.dumps(json.load(sys.stdin), sort_keys=True))')
[ "$expected" = "$actual" ] || { echo "FAIL Assets.list and manifest/default.json differ from stock"; echo " expected $expected"; echo " actual   $actual"; exit 1; }
echo "PASS openfl and lime Assets.list and manifest/default.json match stock"
