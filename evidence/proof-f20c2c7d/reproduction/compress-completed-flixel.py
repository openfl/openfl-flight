from collections import defaultdict
import json
from pathlib import Path
import subprocess
import time

root = Path(__file__).resolve().parent / "flixel-runs"
done = set()
while not (root.parent / "logs/flixel-native-complete").exists():
    for result in sorted(root.glob("linux-*/result.json")):
        try:
            rows = json.loads(result.read_text())
        except (FileNotFoundError, json.JSONDecodeError):
            continue
        demos = defaultdict(list)
        for row in rows:
            demos[row["name"]].append(row)
        for name, checks in demos.items():
            key = (result, name)
            if key in done or {row["host"] for row in checks} != {"sdl", "winit"}:
                continue
            for row in checks:
                for side in ("reference", "candidate"):
                    record = row[side]
                    folder = result.parent / record.get("logDirectory", "")
                    if record.get("result") != "PASS" or not folder.is_dir() or folder.name != name:
                        continue
                    for f in folder.glob("export/*/bin/**/*"):
                        if not f.is_file() or f.is_symlink() or f.suffix == ".gz":
                            continue
                        value = f.stat()
                        if value.st_nlink == 1 and value.st_size >= 1024 * 1024:
                            subprocess.run(["nice", "-n", "15", "gzip", "-1", "--", str(f)], check=True)
            done.add(key)
    time.sleep(45)
