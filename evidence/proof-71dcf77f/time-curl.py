import csv
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import time

root = Path(sys.argv[1])
cache = Path(os.environ["FLIGHTHOST_NATIVE_CACHE"])
assert not any(cache.iterdir()), f"Timing cache is populated: {cache}"

def inventory():
    result = {}
    for archive in sorted(cache.glob("*/libflighthost_toolkit.a")):
        data = archive.stat()
        with archive.open("rb") as stream:
            sha = hashlib.file_digest(stream, "sha256").hexdigest()
        result[str(archive.relative_to(cache))] = {
            "size": data.st_size, "mtimeNs": data.st_mtime_ns, "sha256": sha,
        }
    return result

rows = []
before = inventory()
for lane in ("cold", "warm"):
    output = root / "curl-timings" / lane
    assert not output.exists()
    args = ["node", "host/scripts/build-flight-app.mjs", "hl", os.environ["FLIGHT_DESKTOP_PACKAGE"],
            "test/harness/probes", "LimeCurlProbe", str(output), "", str(root / "curl.hxml")]
    with (root / f"logs/curl-timing-{lane}.log").open("w") as log:
        started = time.perf_counter()
        status = subprocess.run(args, stdout=log, stderr=subprocess.STDOUT).returncode
        elapsed = time.perf_counter() - started
    after = inventory()
    rows.append({"Build":lane, "Elapsed seconds":f"{elapsed:.3f}", "Exit":status,
                 "Archives before":len(before), "Archives after":len(after),
                 "Archive inventory unchanged":before == after})
    (root / f"curl-timing-{lane}-archives.json").write_text(json.dumps(after, indent=2) + "\n")
    before = after
with (root / "curl-timings.tsv").open("w", newline="") as stream:
    writer = csv.DictWriter(stream, fieldnames=rows[0].keys(), delimiter="\t", lineterminator="\n")
    writer.writeheader()
    writer.writerows(rows)
if any(row["Exit"] != 0 for row in rows):
    raise SystemExit(1)
if not rows[0]["Archives after"] or not rows[1]["Archive inventory unchanged"]:
    raise SystemExit("Archive inventory did not establish reuse")
