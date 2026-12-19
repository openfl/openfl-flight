import csv
from pathlib import Path
import re
import shutil

scratch = Path(__file__).resolve().parent
evidence = scratch.parent.parent / "evidence"
out = evidence / "proof-48895be5"

def read_table(path):
    with path.open(newline="") as stream:
        return list(csv.DictReader(stream, delimiter="\t"))

def write_table(path, columns, rows):
    with path.open("w", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=columns, delimiter="\t", lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)

previous = read_table(evidence / "proof-71dcf77f/gate-steps.tsv")
source = scratch / "gate-final-steps.tsv"
current = read_table(source)
assert [int(r["Step"]) for r in current] == list(range(1, 229))
assert len(previous) == 222
paired, added, failures = [], [], []
strip_color = re.compile(r"\x1b\[[0-?]*[ -/]*[@-~]")
for row in current:
    is_new = "url-loader-wire" in row["Command"]
    old = None if is_new else previous[len(paired) - len(added)]
    if old:
        assert old["Command"] == row["Command"], (old, row)
    else:
        assert "url-loader-wire" in row["Command"], row
        added.append(row)
    paired.append({
        "Step":row["Step"], "Source line":row["Source line"], "Previous step":old["Step"] if old else "",
        "Previous exit":old["Exit"] if old else "", "Current exit":row["Exit"], "Log":row["Log"],
    })
    if row["Exit"] != "0":
        text = (scratch / "gate-final-steps" / row["Log"]).read_text(errors="replace")
        lines = [strip_color.sub("", line).strip() for line in text.splitlines()]
        diagnostic = next((line for line in lines if re.search(
            r"Error[: ]|FAIL|Timed out|undefined reference|characters \d+|not found",
            line, re.I) and "warning" not in line.lower()), "")
        failures.append({**paired[-1], "Diagnostic":diagnostic})
assert len(added) == 6
shutil.copy2(source, out / "gate-steps.tsv")
shutil.copytree(scratch / "gate-final-steps", out / "gate-steps", dirs_exist_ok=True)
for name in ("gate-final.exit", "gate-final.log", "gate-launch.exit", "scratch-library-dedup.log"):
    path = scratch / "logs" / name
    if path.exists():
        shutil.copy2(path, out / "logs" / name)
write_table(out / "gate-paired.tsv", list(paired[0]), paired)
write_table(out / "gate-failures.tsv", [*paired[0], "Diagnostic"], failures)
print("Gate", 228 - len(failures), "/ 228")
wire = out / "wire-probe"
wire.mkdir(exist_ok=True)
write_table(wire / "steps.tsv", list(added[0]), added)
for row in added:
    shutil.copy2(scratch / "gate-final-steps" / row["Log"], wire / row["Log"])
print("URLLoader wire", [(r["Step"], r["Exit"]) for r in added])
for row in failures:
    print(row)
