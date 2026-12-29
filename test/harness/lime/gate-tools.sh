#!/bin/bash
# Lime 8.4.0's tools tests on lime-flight's tools, gated against stock: test/harness/lime/gate-tools.sh
# Runs check-tools.sh with the pinned archives in SUITE_PINS (test/harness/vendored-sources.json): the Lime 8.4.0
# release for its templates folder, and utest, hxp and format for the tests themselves, each checked against its
# pinned hash. It compares the run with the committed stock result (stock/lime-8.4.0-tools.json, recorded with
# `check-tools.py record` from Lime 8.4.0's own tools running the same tests) and exits non-zero when a stock-passing
# test fails or does not run, unless tools-not-applicable.json lists it. Run from the repository root. The work
# directory is LIME_TOOLS_OUT, or build/test/lime-tools.
set -euo pipefail
: "${SUITE_PINS:?Set SUITE_PINS to the directory of archives pinned in test/harness/vendored-sources.json}"
here=test/harness/lime
out=${LIME_TOOLS_OUT:-$PWD/build/test/lime-tools}
rm -rf -- "$out"
mkdir -p "$out"
out=$(cd "$out" && pwd)
# The tests run lime and haxelib themselves, so the run keeps the gate's registrations (lime from this clone, hxcpp)
# and adds the pinned test libraries to them.
registry=$(haxelib config | tail -1)
python3 - "$SUITE_PINS" "$out" "$registry" <<'PY'
import hashlib, json, sys
from pathlib import Path
from zipfile import ZipFile
pins = json.loads(Path("test/harness/vendored-sources.json").read_text())
source, out = Path(sys.argv[1]), Path(sys.argv[2])
libraries = {
    "lime": ("lime-8.4.0-haxelib.zip", pins["OpenFL suite Lime 8.4 release"]["sha256"]),
    "utest": ("utest-1.13.2.zip", pins["OpenFL suite utest"]["sha256"]),
    "hxp": ("hxp.zip", None),
    "format": ("format.zip", None),
}
registry = out / "haxelib"
registry.mkdir()
for entry in Path(sys.argv[3]).iterdir():
    if entry.name not in ("utest", "hxp", "format") and not entry.name.startswith("."):
        (registry / entry.name).symlink_to(entry.resolve())
for name, (archive, expected) in libraries.items():
    path = source / archive
    digest = hashlib.file_digest(path.open("rb"), "sha256").hexdigest()
    if expected is None:
        expected = pins[name]["sha256"]
    if digest != expected:
        sys.exit(f"Unexpected archive hash for {path}: {digest}")
    with ZipFile(path) as zip:
        zip.extractall(out / name)
    root = sorted((out / name).rglob("haxelib.json"), key=lambda manifest: len(manifest.parts))[0].parent
    if name != "lime":
        (registry / name).mkdir()
        (registry / name / ".dev").write_text(f"{root}\n")
    else:
        (out / "lime-8.4.0").symlink_to(root)
PY
status=0
LIME_84_SOURCE="$out/lime-8.4.0" HAXELIB_PATH="$out/haxelib" sh "$here/check-tools.sh" "$out/work" > "$out.log" 2>&1 || status=$?
grep -E "^(assertations|successes|errors|failures):" "$out.log" || true
[ "$status" = 0 ] || echo "Lime's tools tests exited $status (log: $out.log); the comparison below gates it"
python3 "$here/check-tools.py" compare "$here/stock/lime-8.4.0-tools.json" "$out.log"
