#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
mount --bind "$p/runs" /tmp/quimby-haxeflixel-b12
while test "$(find "$p" -maxdepth 1 -name '*.exit' -size +0c | wc -l)" -lt 10; do sleep 5; done
for mode in openfl-flight stock-openfl; do
 cases=$(python3 - "$p/runs/$mode-web/result.json" <<'PY'
import json
import sys
from pathlib import Path
rows=json.loads(Path(sys.argv[1]).read_text())
print(",".join(row["name"] for row in rows if any(
    "exceeded its 90s timeout" in row[side].get("detail","") for side in ("reference","candidate")
)))
PY
 )
 if test -n "$cases"; then bash "$p/run-timeout-replay.sh" "$mode" html5 web "$cases"; fi
done
printf 'done\n' > "$p/timeout-replay.done"
