#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
cd "$p/../.."
base="$PWD"
prior="$base/build-cache/proof-layout/product/build-cache/proof-layout"
pins="$base/../flight-08-wrap-evidence/pins"
. build/quimby-flight-08/gate-env.sh
mode=$1 target=$2 runtime=$3
export FLIGHT_HX_ROOT="$prior/Flight-hx"
export FLIGHT_DESKTOP_HAXELIB="$p/desktop-sdk"
export CHROMIUM="$p/product/test/harness/chromium-flight.sh" CHROMIUM_BINARY=/tmp/integration-chromium
export npm_config_cache="$prior/npm-cache" npm_config_offline=true
export HXCPP_COMPILE_CACHE="$p/hxcpp-cache-$mode-tail" HXCPP_COMPILE_THREADS=2
unset HAXELIB_PATH HAXEFLIXEL_DEMO HAXEFLIXEL_LINUX_HOST HAXEFLIXEL_LINUX_RUNTIME HAXEFLIXEL_CANDIDATE
if [[ $mode == stock-openfl ]]; then export HAXEFLIXEL_CANDIDATE=stock-openfl; fi
if [[ $target == linux ]]; then export HAXEFLIXEL_LINUX_RUNTIME="$runtime"; fi
export HAXEFLIXEL_DEMO='Effects/FlxFloodFill,Effects/FloodFill,Features/FlxShape,UserInterface/Cursor,Features/Replay,Features/ScaleModes,Features/Save,Editors/TexturePackerAtlas,Graphics/FlxAsepriteUtil,Editors/FlxPexParser,Effects/FlxSimplex,Effects/FlxTween,Effects/Parallax,Features/CollisionAndGrouping,Features/Colors,Features/FlxSubState,Features/Tilemap,Input/GridMovement,Features/FlxPieDial,Other/FlxAtlas,Features/HeatmapPathfinding'
label="$mode-$runtime-tail"
exec 9>"$p/$label.lock"
flock 9
if test -s "$p/$label.exit"; then exit 0; fi
export TMPDIR="/tmp/quimby-haxeflixel-layout/tmp-$label"
mkdir -p "$TMPDIR"
cd /tmp/quimby-haxeflixel-layout
for dir in / /tmp "$PWD"; do test ! -e "${dir%/}/.haxelib"; done
code=0
xvfb-run -a node "$p/product/scripts/check-haxeflixel.mjs"  "$pins/haxeflixel.tar.gz" "$pins/haxeflixel-demos.tar.gz"  /tmp/integration-flight-hx/.haxelib/lime/8,3,2 "$base/../lime-reference-work.6RgGPL/openfl"  "$FLIGHT_HX_ROOT" "$PWD/$label" "$target" --expanded > "$p/$label.log" 2>&1 || code=$?
printf '%s\n' "$code" > "$p/$label.exit"
