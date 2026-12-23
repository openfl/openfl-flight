from collections import defaultdict
import hashlib
import os
from pathlib import Path

root = Path(__file__).resolve().parent / "flixel-runs"
files_by_size = defaultdict(list)
for result in root.glob("*/result.json"):
    for reference in result.parent.glob("run-*/reference-lime"):
        for folder in (reference / "ndll", reference / "templates/bin"):
            for f in folder.rglob("*"):
                if f.is_symlink() or not f.is_file() or f.suffix not in {".ndll", ".so", ".hdll", ".a", ".dll", ".dylib"}:
                    continue
                stat = f.stat()
                if stat.st_size >= 1024 * 1024:
                    files_by_size[(stat.st_dev, stat.st_size, stat.st_mode)].append(f)

saved = 0
for (_, size, _), files in files_by_size.items():
    if len(files) < 2:
        continue
    installed = {}
    for f in files:
        with f.open("rb") as stream:
            digest = hashlib.file_digest(stream, "sha256").digest()
        original = installed.setdefault(digest, f)
        if original == f or os.path.samefile(original, f):
            continue
        temporary = f.with_name(f.name + ".quimby-identical")
        os.link(original, temporary)
        os.replace(temporary, f)
        saved += size
print(f"Coalesced {saved // (1024 * 1024)} MiB of identical reference-library copies")
