#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$p/../.." && pwd)
mount --bind "$p" /tmp/quimby-d07e13ce
p=/tmp/quimby-d07e13ce
cd "$root"
. build/quimby-flight-08/gate-env.sh
prior="$root/build-cache/proof-layout/product/build-cache/proof-layout"
pins="$root/../flight-08-wrap-evidence/pins"
export TMPDIR="$p/tmp-tests" npm_config_cache="$prior/npm-cache" npm_config_offline=true
export CHROMIUM_BINARY=/tmp/integration-chromium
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
 local project_dir=openfl-9.5.2
 if [[ "$edition" == 9.6.0-dev ]]; then project_dir=openfl-9.6.0-dev-ca023f9; fi
 local projects=()
 mapfile -t projects < <(find "test/harness/openfl-suite/vendor/$project_dir/tests" -mindepth 2 -maxdepth 2 -name project.xml -printf "%h\n" | sed "s|.*/||" | sort)
 if [[ "$route" == flight-sdl-hl ]]; then runtime=hl; sdk="$prior/desktop-sdk"; fi
 if [[ "$route" == flight-npm-esm ]]; then
  test -s "$root/build-cache/proof-bd739583/logs/npm-build.exit"
  test "$(cat "$root/build-cache/proof-bd739583/logs/npm-build.exit")" = 0
  package_args=(--npm-reference /tmp/integration-openfl-npm/openfl-9.5.2.tgz --npm-package "$root/build-cache/proof-bd739583/npm-package")
 fi
 record "$edition-$route" xvfb-run -a python3 -u test/harness/openfl-suite/run.py "$edition" "$route" "$p/matrix/$edition-$route" "${projects[@]}" \
  --lime83 /tmp/integration-flight-hx/.haxelib/lime/8,3,2 --utest-archive "$pins/utest-1.13.2.zip" \
  --library "hxp=$pins/hxp.zip" --library "format=$pins/format.zip" --library "hxcpp=$HXCPP_HAXELIB" \
  --flight-sdk "$sdk" --flight-hx "$prior/Flight-hx" --stock-results "$root/evidence/openfl-matrix-b9/$edition-stock-$runtime.json" \
  --chromium "$PWD/test/harness/chromium-flight.sh" "${package_args[@]}"
}
for route in flight-npm-esm; do
 (for edition in 9.5.2 9.6.0-dev; do suite "$edition" "$route"; done) &
done
wait
