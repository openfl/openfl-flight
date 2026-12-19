from collections import Counter
import csv
import importlib.util
from pathlib import Path
import re

p = Path(__file__).resolve().parent
out = p.parent.parent / "evidence/proof-4dadb6ed"
out.mkdir(parents=True, exist_ok=True)
harness = p / "product/test/harness/lime"
spec = importlib.util.spec_from_file_location("lime_units", harness / "check-unit.py")
lime = importlib.util.module_from_spec(spec)
spec.loader.exec_module(lime)
rows = []
for lane, column in (("hl", 2), ("chromium", 4)):
    stock_path = p / f"logs/lime-unit-stock-{lane}-run.log"
    candidate_path = p / f"logs/lime-unit-flight-{lane}-previous-coverage-run.log"
    if lane == "hl" and (p / "logs/lime-unit-flight-hl-direct-run.log").is_file():
        candidate_path = p / "logs/lime-unit-flight-hl-direct-run.log"
    if not candidate_path.is_file() or '"complete":true' not in candidate_path.read_text(errors="replace"):
        continue
    stock = lime.records(stock_path)
    candidate = lime.records(candidate_path)
    print(lane, "stock", Counter(r["state"] for r in stock.values()), "candidate raw", Counter(r["state"] for r in candidate.values()))
    for line in (harness / "README.md").read_text().splitlines():
        if not line.startswith("| `"):
            continue
        fields = line.strip("|").split("|")
        if len(fields) != 5:
            continue
        counts = re.match(r"(\d+)/(\d+)/(\d+)", fields[column].strip())
        if not counts:
            continue
        name = fields[0].strip().strip("`")
        baseline = tuple(int(n) for n in counts.groups())
        if not baseline[1] and name != "graphics.ImagePixelTest":
            continue
        gate = {key for key, result in stock.items()
                if key.rpartition(".")[0] == name and result["state"] == "pass"}
        current = (sum(candidate[key]["state"] == "pass" for key in gate & candidate.keys()),
                   len(gate & candidate.keys()), len(gate))
        rows.append((lane, name, *baseline, *current, baseline != current))
    print(lane, "matched stock", sum(x[5] for x in rows if x[0] == lane),
          "reported", sum(x[6] for x in rows if x[0] == lane))
with (out / "lime-class-delta.tsv").open("w", newline="") as stream:
    writer = csv.writer(stream, delimiter="\t", lineterminator="\n")
    writer.writerow(("Lane", "Class", "Previous pass", "Previous reported", "Previous stock pass",
                     "Current pass", "Current reported", "Current stock pass", "Changed"))
    writer.writerows(rows)
for row in rows:
    if row[-1]:
        print(*row, sep="\t")
