import csv
import json
import re
import runpy
import shutil
from collections import Counter
from pathlib import Path

root = Path(__file__).resolve().parent
out = root.parents[1] / "repo/evidence/proof-f2c547ed"
(out / "logs").mkdir(parents=True, exist_ok=True)
for path in (root / "logs").iterdir():
    if path.is_file():
        shutil.copy2(path, out / "logs" / path.name)

def table(name, headings, rows):
    with (out / name).open("w", newline="") as stream:
        writer = csv.writer(stream, delimiter="\t", lineterminator="\n")
        writer.writerow(headings)
        writer.writerows(rows)

harness = runpy.run_path(str(root / "product/test/harness/lime/check-unit.py"))
totals, methods = [], []
for group in ("legacy", "regression", "text", "curl"):
    for lane in ("hl", "cpp"):
        raw = root / "logs" / f"lime-{group}-{lane}-run.log"
        retry = root / "logs/lime-text-hl-retry.log"
        if group == "text" and lane == "hl" and retry.is_file():
            if re.search(r'^LIME_UNIT .*"complete"\s*:\s*true', retry.read_text(errors="replace"), re.MULTILINE):
                raw = retry
        if not raw.exists():
            continue
        text = raw.read_text(errors="replace")
        complete = bool(re.search(r'^LIME_UNIT .*"complete"\s*:\s*true', text, re.MULTILINE))
        occurrences = list(re.findall(r"^Running (.*)$", text, re.MULTILINE))
        counters = dict(re.findall(r"^(assertations|successes|failures|errors|warnings): (\d+)$", text, re.MULTILINE))
        records = harness["records"](raw) if complete else {}
        states = Counter()
        for name, row in sorted(records.items()):
            if name.rsplit(".", 1)[-1].startswith(("test", "spec")):
                states[row["state"]] += 1
                methods.append((group, lane, name, row["state"], json.dumps(row.get("detail", []), ensure_ascii=False)))
        totals.append((group, lane, str(complete), occurrences[0] if occurrences else "unreported",
                       sum(states.values()), states["pass"], states["fail"], states["skip"],
                       counters.get("assertations", "unreported"), counters.get("successes", "unreported"),
                       counters.get("failures", "unreported")))
table("lime-methods.tsv", ("Group","Runtime","Method","Outcome","Detail"), methods)
table("lime-summary.tsv", ("Group","Runtime","Completed","First method","Methods","Pass","Fail","Skip",
                           "Assertions","Assertion passes","Assertion failures"), totals)
table("check-exits.tsv", ("Check","Exit"), (
    (path.stem, path.read_text().strip()) for path in sorted((root / "logs").glob("*.exit"))
))
if (root / "gate-steps.tsv").is_file():
    shutil.copy2(root / "gate-steps.tsv", out / "gate-steps.tsv")
    shutil.copytree(root / "gate-steps", out / "gate-steps", dirs_exist_ok=True)
