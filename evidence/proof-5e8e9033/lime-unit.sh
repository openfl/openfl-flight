#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$p/../.." && pwd)
mount --bind "$p" /tmp/quimby-5e8e9033
p=/tmp/quimby-5e8e9033
cd "$root"
. build/quimby-flight-08/gate-env.sh
env_stock="$root/build/quimby-flight-08/lime84-stock-packages"
stock=$(cat "$env_stock/lime-library-path.txt")
prior="$root/build-cache/proof-layout/product/build-cache/proof-layout"
export FLIGHT_HX_ROOT="$prior/Flight-hx" FLIGHT_WEB_PACKAGE="$prior/Flight-hx"
export FLIGHT_DESKTOP_PACKAGE="$prior/desktop-sdk" FLIGHT_DESKTOP_HAXELIB="$prior/desktop-sdk"
export LIME_TOOLS_SUPPORT=/tmp/integration-flight-hx/.haxelib/lime/8,3,2/src
export CHROMIUM="$p/product/test/harness/chromium-flight.sh" CHROMIUM_BINARY=/tmp/integration-chromium
export SDL_AUDIODRIVER=dummy SDL_AUDIO_DRIVER=dummy SDL_VIDEODRIVER=x11 SDL_VIDEO_DRIVER=x11
export npm_config_cache="$prior/npm-cache" npm_config_offline=true
suite="$p/product/test/harness/lime"
mode=$1
lane=$2
suffix=${3:-}
label="$mode-$lane$suffix"
project="$p/lime-unit/$label"
mkdir -p "$project" "$p/lime-unit/tmp-$label"
export TMPDIR="$p/lime-unit/tmp-$label"
record() {
 local name=$1 code=0
 shift
 "$@" > "$p/logs/lime-unit-$label-$name.log" 2>&1 || code=$?
 printf '%s\n' "$code" > "$p/logs/lime-unit-$label-$name.exit"
 return "$code"
}
args=()
if [[ $mode == stock ]]; then args+=(--reference); else args+=(--stock-log "$p/logs/lime-unit-stock-$lane-run.log"); fi
if [[ -n ${LIME_UNIT_CLASSES:-} ]]; then args+=(--classes "$LIME_UNIT_CLASSES"); fi
record prepare python3 "$suite/check-unit.py" prepare "$project" "${args[@]}"
cd "$project"
export HAXELIB_PATH="$project/.haxelib"
mkdir -p "$HAXELIB_PATH"
register() {
 mkdir -p "$HAXELIB_PATH/$1"
 printf '%s\n' "$2" > "$HAXELIB_PATH/$1/.dev"
}
register utest "$suite/vendor/utest-1.13.2"
for name in hxp format; do
 manifest=$(find "$p/lime-unit/deps/$name" -name haxelib.json -print -quit)
 register "$name" "$(dirname "$manifest")"
done
register hxcpp "$HXCPP_HAXELIB"
if [[ $mode == stock ]]; then
 register lime "$stock"
 while IFS=$'\t' read -r name location; do register "$name" "$location"; done < <(
  python3 -c 'import json,sys; [print(k,v,sep=chr(9)) for k,v in json.load(open(sys.argv[1])).items()]' "$env_stock/offline-libraries.json"
 )
else
 register lime "$p/product/lime"
 register flighthost "$p/product/host"
 if [[ $lane == hl ]]; then register flight "$prior/desktop-sdk"; else register flight "$prior/Flight-hx"; fi
fi
if [[ $lane == hl ]]; then
 if [[ $mode == stock ]]; then runtime="$stock/templates/bin/hl/Linux64"; else runtime=/tmp/integration-flight-hx/.haxelib/lime/8,3,2/templates/bin/hl/Linux64; fi
 export PATH="$runtime:$PATH" LD_LIBRARY_PATH="$p/lime-unit/native-libs:$runtime:$LD_LIBRARY_PATH"
 record run timeout 750 xvfb-run -a haxelib run lime test linux -hl -release -Dtravis
else
 record build timeout 300 haxelib run lime build html5 -Dtravis
 html=$(find "$project/bin" -type f -name index.html -print -quit)
 test -n "$html"
 python3 -u -m http.server 0 --bind 127.0.0.1 --directory "$(dirname "$html")" > "$p/logs/lime-unit-$label-server.log" 2>&1 &
 server=$!
 trap 'kill "$server" 2>/dev/null || true' EXIT
 for attempt in {1..40}; do
  port=$(sed -n 's/.* port \([0-9][0-9]*\) .*/\1/p' "$p/logs/lime-unit-$label-server.log" | head -1)
  if [[ -n $port ]]; then break; fi
  sleep .1
 done
 record run xvfb-run -a node "$suite/run-unit-chromium.mjs" "http://127.0.0.1:$port/index.html" 240
fi
