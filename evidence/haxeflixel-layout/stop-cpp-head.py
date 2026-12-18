import json
import os
from pathlib import Path
import signal

root = Path(__file__).resolve().parent
proc = Path("/proc")
manifest = json.loads((root / "product/test/display-smoke/haxeflixel-demos.json").read_text())
head_names = {Path(row["demo"]).name for row in manifest[:22]}
script = str(root / "product/scripts/check-haxeflixel.mjs").encode()

def read_rows(path):
    try:
        return json.loads(path.read_text())
    except (FileNotFoundError, json.JSONDecodeError):
        return []

def snapshot():
    processes = {}
    for path in proc.iterdir():
        if not path.name.isdecimal():
            continue
        try:
            stat = (path / "stat").read_text().rsplit(")", 1)[1].split()
            processes[int(path.name)] = int(stat[1]), stat[19]
        except (FileNotFoundError, ProcessLookupError):
            continue
    return processes

for mode in ("openfl-flight", "stock-openfl"):
    label = f"{mode}-cpp"
    if (root / f"{label}.exit").exists():
        continue
    rows = read_rows(root / "runs" / label / "result.json")
    first = {(row["host"], row["name"]) for row in rows if row["name"] in head_names}
    if len(first) != 44:
        continue
    tail = read_rows(root / "runs" / f"{label}-tail" / "result.json")
    if not tail:
        continue
    output = f"/tmp/quimby-haxeflixel-layout/{label}".encode()
    matches = []
    for path in proc.iterdir():
        if not path.name.isdecimal():
            continue
        try:
            args = (path / "cmdline").read_bytes().split(b"\0")
            if len(args) > 2 and args[1] == script and output in args:
                matches.append(int(path.name))
        except (FileNotFoundError, ProcessLookupError, PermissionError):
            continue
    if not matches:
        continue
    assert len(matches) == 1
    pid = matches[0]
    os.kill(pid, signal.SIGSTOP)
    try:
        processes = snapshot()
        descendants = [pid]
        for parent in descendants:
            descendants.extend(child for child,(ppid, _) in processes.items() if ppid == parent)
        for child in descendants[:0:-1]:
            try:
                os.kill(child, signal.SIGTERM)
            except ProcessLookupError:
                pass
    finally:
        os.kill(pid, signal.SIGTERM)
        os.kill(pid, signal.SIGCONT)
    print(f"{label} captured all 44 head rows. The tail shard covers the rest.")
