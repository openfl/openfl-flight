#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$p/../.." && pwd)
mount --bind "$p" /tmp/quimby-a76fc748
p=/tmp/quimby-a76fc748
cd "$root"
. build/quimby-flight-08/gate-env.sh
prior="$root/build-cache/proof-layout/product/build-cache/proof-layout"
pins="$root/../flight-08-wrap-evidence/pins"
export TMPDIR="$p/tmp-tests" npm_config_cache="$prior/npm-cache" npm_config_offline=true
export CHROMIUM_BINARY=/tmp/integration-chromium
export HXCPP_COMPILE_THREADS=4 FLIGHTHOST_NATIVE_CACHE="$p/toolkit-cache" HXCPP_COMPILE_CACHE="$prior/hxcpp-cache-samples"
export LIBGL_ALWAYS_SOFTWARE=1 XDG_SESSION_TYPE=x11 SDL_AUDIODRIVER=dummy SDL_AUDIO_DRIVER=dummy
cd "$p/product"
record() {
 local name=$1 code=0
 shift
 "$@" > "$p/logs/$name.log" 2>&1 || code=$?
 printf '%s\n' "$code" > "$p/logs/$name.exit"
}
suite() {
 local edition=$1 route=$2 runtime=chromium sdk="$prior/Flight-hx"
 local package_args=()
 if [[ "$route" == flight-lime-chromium ]]; then package_args=(--openfl-archive "$pins/openfl-9.5.2-source.tar.gz"); fi
 local project_dir=openfl-9.5.2
 if [[ "$edition" == 9.6.0-dev ]]; then project_dir=openfl-9.6.0-dev-ca023f9; fi
 local projects=()
 mapfile -t projects < <(find "test/harness/openfl-suite/vendor/$project_dir/tests" -mindepth 2 -maxdepth 2 -name project.xml -printf "%h\n" | sed "s|.*/||" | sort)
 projects=(socket urlloader urlrequest)
 if [[ "$route" == flight-sdl-hl ]]; then runtime=hl; sdk="$root/build-cache/proof-71dcf77f/desktop-sdk"; fi
 if [[ "$route" == flight-sdl-cpp ]]; then runtime=cpp; sdk="$root/build-cache/proof-71dcf77f/desktop-sdk"; fi
 if [[ "$edition" == 9.6.0-dev && "$runtime" != chromium ]]; then projects+=(utils); fi
 if [[ "$route" == flight-npm-esm ]]; then
  until [[ -s "$p/logs/npm-build.exit" ]]; do sleep 2; done
  test "$(cat "$p/logs/npm-build.exit")" = 0
  package_args=(--npm-reference /tmp/integration-openfl-npm/openfl-9.5.2.tgz --npm-package "$p/npm-package")
 fi
 record "$edition-$route" xvfb-run -a python3 -u test/harness/openfl-suite/run.py "$edition" "$route" "$p/matrix/$edition-$route" "${projects[@]}" \
  --lime83 /tmp/integration-flight-hx/.haxelib/lime/8,3,2 --utest-archive "$pins/utest-1.13.2.zip" \
  --library "hxp=$pins/hxp.zip" --library "format=$pins/format.zip" --library "hxcpp=$HXCPP_HAXELIB" \
  --flight-sdk "$sdk" --flight-hx "$prior/Flight-hx" --stock-results "$root/evidence/openfl-matrix-b9/$edition-stock-$runtime.json" \
  --chromium "$PWD/test/harness/chromium-flight.sh" "${package_args[@]}"
}
wait
for edition in 9.5.2 9.6.0-dev; do
  suite "$edition" flight-sdl-hl &
  suite "$edition" flight-sdl-cpp &
  suite "$edition" flight-chromium &
done
wait
