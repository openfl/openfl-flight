#!/usr/bin/env bash
set -eo pipefail
p=$(cd "$(dirname "$0")" && pwd)
minimum=$((1900 * 1024 * 1024))
available=$(df -B1 --output=avail "$p" | tail -1)
test "$available" -ge "$minimum"
for mode in "${1:-stock-openfl}" "${2:-openfl-flight}"; do
  for segment in head tail; do
    available=$(df -B1 --output=avail "$p" | tail -1)
    test "$available" -ge "$minimum"
    demos=$(python3 - "$p" "$mode" "$segment" <<'PY'
from pathlib import Path
import json
import sys
root, mode, segment = Path(sys.argv[1]), sys.argv[2], sys.argv[3]
source = root / "product/test/display-smoke/haxeflixel-demos.json"
catalog = json.loads(source.read_text())
subset = catalog[:22] if segment == "head" else catalog[22:]
suffix = "" if segment == "head" else "-tail"
result = root / "flixel-runs" / f"linux-{mode}-cpp{suffix}" / "result.json"
passed = {(c["name"], c["host"]) for c in json.loads(result.read_text())
          if c["reference"]["result"] == c["candidate"]["result"] == "PASS"}
remaining = [entry["demo"] for entry in subset
             if not all((Path(entry["demo"]).name, host) in passed for host in ("sdl", "winit"))]
print(",".join(remaining))
PY
)
    [[ -n "$demos" ]] || continue
    QUIMBY_FLIXEL_DEMOS="$demos" QUIMBY_FLIXEL_CPP_CACHE="hxcpp-flixel-$mode" \
      unshare -Ur -m bash "$p/flixel-native-early.sh" "$mode" cpp "resume-$segment"
    nice -n 15 python3 "$p/dedupe-reference-libraries.py" >> "$p/logs/flixel-reference-dedupe.log"
  done
done
