"""Store byte-identical libraries from completed gate probes once in scratch."""
import csv
import hashlib
import os
from pathlib import Path
import stat
import time

root = Path(__file__).resolve().parent
outputs = root / "gate-final-out"
source = (root / "product/test/flight-app/gate.sh").read_text().splitlines()
names = ("libflight_ffi.so", "flight.hdll")
anchors = {}
processed = set()

def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()

while True:
    with (root / "gate-final-steps.tsv").open(newline="") as f:
        completed = max((int(r["Source line"]) for r in csv.DictReader(f, delimiter="\t")), default=0)
    for directory in sorted(outputs.iterdir()):
        if not directory.is_dir() or directory in processed:
            continue
        refs = [n for n, line in enumerate(source, 1)
                if f'$out/{directory.name}/' in line or f'$out/{directory.name}"' in line]
        if not refs or max(refs) > completed:
            continue
        # The last source line occurs twice in the SDL/Winit loop. Wait past the
        # loop before consolidating any of its inputs.
        if max(refs) >= 237 and completed < 280:
            continue
        for path in sorted(directory.rglob("*")):
            if path.name not in names or path.is_symlink() or not path.is_file():
                continue
            path_stat = path.stat()
            key = (path.name, path_stat.st_size, stat.S_IMODE(path_stat.st_mode), digest(path))
            anchor = anchors.setdefault(key, path)
            if path == anchor or path.samefile(anchor):
                continue
            link = path.with_name(f".{path.name}.verified-hardlink")
            os.link(anchor, link)
            os.replace(link, path)
            print(f"{key[-1]} {path.relative_to(outputs)} shares {anchor.relative_to(outputs)}", flush=True)
        processed.add(directory)
    if (root / "logs/gate-final.exit").exists():
        break
    time.sleep(20)
