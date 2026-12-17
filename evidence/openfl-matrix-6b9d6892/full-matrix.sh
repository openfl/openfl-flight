#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/../.."
p="$PWD/build-cache/proof-6b9d6892"
s="$PWD/build-cache/proof-6b9d6892"
out="$p/full-matrix"
. build/quimby-flight-08/gate-env.sh
export npm_config_cache="$p/npm-cache" npm_config_offline=false
export TMPDIR="$p/tmp" HXCPP_COMPILE_THREADS=4
edition=$1
route=$2
if [[ $route == *chromium || $route == flight-npm-esm ]]; then
    CHROMIUM="$PWD/toolchain/bin/chromium"
    test -x "$CHROMIUM"
fi
runtime=${route##*-}
sdk="$p/desktop-sdk"
if [[ $runtime == chromium ]]; then sdk="$p/Flight-hx"; fi
if [[ $route == flight-npm-esm ]]; then runtime=chromium; fi
if [[ $runtime == cpp ]]; then
  export HXCPP_COMPILE_CACHE="$p/hxcpp-cache-$route"
  export TMPDIR='/home/joshua/.quimby/workspaces/4d0661cc-d5a0-4539-9291-68007b2ad606/.quimby/agents/bf06e57e-c3dd-43cd-bf99-d8429ef9ccfa/repo/build-cache/proof-6b9d6892/tmp-cpp-retry'
fi
name=openfl-9.5.2
if [[ $edition == 9.6.0-dev ]]; then name=openfl-9.6.0-dev-ca023f9; fi
mapfile -t projects < <(python3 - "$name" "$p/$route/results.json" "$edition" "$runtime" <<'PY'
import json
import sys
from pathlib import Path
name, old, edition, runtime = sys.argv[1:]
project_tree = Path("test/harness/openfl-suite/vendor")/name/"tests"
previous = Path(old)
seen = set()
if edition == "9.5.2" and runtime != "chromium" and previous.is_file():
    seen = set(json.loads(previous.read_text())["projects"])
for project in sorted(project_tree.glob("*/project.xml")):
    if project.parent.name not in seen:
        print(project.parent.name)
PY
)
pins="$PWD/../flight-08-wrap-evidence/pins"
extra=()
case $route in
 flight-npm-esm) extra+=(--npm-reference /tmp/integration-openfl-npm/openfl-9.5.2.tgz --npm-package "$p/npm-package");;
 flight-lime-chromium) extra+=(--openfl-archive "$pins/openfl-9.5.2-source.tar.gz");;
esac
python3 "$s/runner/full.py" "$edition" "$route" "$out/$edition-$route" "${projects[@]}" \
    --lime83 /tmp/integration-flight-hx/.haxelib/lime/8,3,2 --utest-archive "$pins/utest-1.13.2.zip" \
    --library "hxp=$pins/hxp.zip" --library "format=$pins/format.zip" --library "hxcpp=$HXCPP_HAXELIB" \
    --flight-hx "$p/Flight-hx" --flight-sdk "$sdk" --chromium "$CHROMIUM" \
    --stock-results "$out/stock/$edition-stock-$runtime.json" "${extra[@]}"
