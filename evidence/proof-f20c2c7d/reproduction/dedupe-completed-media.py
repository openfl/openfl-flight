from collections import defaultdict
import hashlib
import json
import os
from pathlib import Path

root = Path(__file__).resolve().parent / "flixel-runs"
groups = defaultdict(set)
extensions = {".png", ".jpg", ".jpeg", ".ogg", ".wav", ".mp3", ".mp4", ".ttf"}
for result in root.glob("*/result.json"):
    try:
        rows = json.loads(result.read_text())
    except (FileNotFoundError, json.JSONDecodeError):
        continue
    for row in rows:
        for side in ("reference", "candidate"):
            record = row[side]
            folder = result.parent / record.get("logDirectory", "")
            if record["result"] != "PASS" or folder.name != row["name"] or not folder.is_dir():
                continue
            for f in folder.glob("export/**/*"):
                if f.suffix.lower() not in extensions or f.is_symlink() or not f.is_file():
                    continue
                stat = f.stat()
                if stat.st_size >= 32 * 1024:
                    groups[stat.st_dev, stat.st_mode, stat.st_size].add(f)

saved = 0
for (_, _, size), files in groups.items():
    if len(files) < 2:
        continue
    originals = {}
    for f in sorted(files):
        try:
            with f.open("rb") as stream:
                digest = hashlib.file_digest(stream, "sha256").digest()
            original = originals.setdefault(digest, f)
            if os.path.samefile(original, f):
                continue
            temporary = f.with_name(f.name + ".quimby-identical")
            unique = f.stat().st_nlink == 1
            os.link(original, temporary)
            os.replace(temporary, f)
            if unique:
                saved += size
        except FileNotFoundError:
            continue
print(f"Coalesced {saved // (1024 * 1024)} MiB of identical generated media copies")
