from collections import defaultdict
from pathlib import Path
import hashlib
import json
import time

root = Path(__file__).resolve().parent
runs = root / "flixel-runs"
log = root / "logs/flixel-disposable-builds.tsv"
marker = root / "logs/flixel-native-complete"
while not marker.exists():
    for result in runs.glob("linux-*/result.json"):
        try:
            rows = json.loads(result.read_text())
        except (FileNotFoundError, json.JSONDecodeError):
            continue
        by_demo = defaultdict(list)
        for row in rows:
            by_demo[row["name"]].append(row)
        for name, cases in by_demo.items():
            if {row["host"] for row in cases} != {"sdl", "winit"}:
                continue
            for row in cases:
                for side in ("reference", "candidate"):
                    completed = row[side]
                    folder = result.parent / completed.get("logDirectory", "")
                    if completed.get("result") != "PASS" or folder.name != name:
                        continue
                    for archived in folder.glob("export/*/bin/**/*.gz"):
                        try:
                            resolved = archived.resolve(strict=True)
                            if resolved != archived or not resolved.is_relative_to(runs):
                                continue
                            with archived.open("rb") as stream:
                                digest = hashlib.file_digest(stream, "sha256").hexdigest()
                            with log.open("a") as evidence:
                                evidence.write(f"{digest}\t{archived.stat().st_size}\t{archived.relative_to(root)}\n")
                            archived.unlink()
                        except FileNotFoundError:
                            continue
    time.sleep(40)
