import csv
import json
from pathlib import Path
import re
import shutil

scratch = Path(__file__).resolve().parent
evidence = scratch.parent.parent / "evidence"
out = evidence / "proof-2a3c8200"
baseline_path = evidence / "proof-lime84-precffi/classes.tsv"
current_path = scratch / "classes.tsv"

def read_table(path):
    with path.open(newline="") as stream:
        reader = csv.DictReader(stream, delimiter="\t")
        return list(reader.fieldnames), {row["Class"]: row for row in reader}

def write_table(path, columns, rows):
    with path.open("w", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=columns, delimiter="\t", lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)

def count(row, field):
    return int(row[field])

def metrics(rows):
    return {
        "Classes attempted":len(rows),
        "Classes compiled":sum(r["Compiled"] == "True" for r in rows.values()),
        "Class build failures":sum(r["Compiled"] == "False" for r in rows.values()),
        "Classes with complete run reports":sum(r["Suite complete"] == "True" for r in rows.values()),
        "Classes printing No tests executed":sum(r["Printed No tests executed"] == "True" for r in rows.values()),
        "Classes with executed methods":sum(count(r, "Tests executed") > 0 for r in rows.values()),
        "Classes with at least one pass":sum(count(r, "Passed") > 0 for r in rows.values()),
        "Classes fully passing":sum(is_clean(r) for r in rows.values()),
        "Tests executed":sum(count(r, "Tests executed") for r in rows.values()),
        "Tests passed":sum(count(r, "Passed") for r in rows.values()),
        "Tests failed":sum(count(r, "Failed") for r in rows.values()),
        "Setup failures":sum(count(r, "Setup failures") for r in rows.values()),
        "Timeouts":sum("124" in (r["Prepare exit"], r["Build exit"], r["Run exit"]) for r in rows.values()),
        "Not applicable":sum(int(r.get("Not applicable", "0")) for r in rows.values()),
    }

def is_clean(row):
    return count(row, "Passed") > 0 and row["Suite complete"] == "True" and row["Run exit"] == "0" and count(row, "Failed") == count(row, "Setup failures") == 0

def status(row):
    if row["Prepare exit"] != "0":
        return f'prepare exit {row["Prepare exit"]}'
    if row["Compiled"] != "True":
        return f'build exit {row["Build exit"] or "n/a"}'
    return "built"

columns, before = read_table(baseline_path)
current_columns, after = read_table(current_path)
assert set(before) == set(after) and len(after) == 188
assert sum(count(r, "Not applicable") for r in after.values()) == len(json.loads((out / "not-applicable.json").read_text()))
for row in after.values():
    assert count(row, "Tests executed") == count(row, "Passed") + count(row, "Failed")

movement = {}
for label, predicate in (
    ("built", lambda r:r["Compiled"] == "True"),
    ("executing", lambda r:count(r, "Tests executed") > 0),
    ("at least one pass", lambda r:count(r, "Passed") > 0),
    ("fully passing", is_clean),
):
    old = {n for n, r in before.items() if predicate(r)}
    new = {n for n, r in after.items() if predicate(r)}
    movement[label] = {"gained":sorted(new - old), "lost":sorted(old - new)}

comparison_column = "Post-b18 full 2a3c8200"
if comparison_column not in columns:
    columns.append(comparison_column)
delta = []
failures = []
for name, old in before.items():
    new = after[name]
    parts = [f"{new[field]} {label}" for field, label in (
        ("Tests executed", "executed"), ("Passed", "passed"), ("Failed", "failed"), ("Not applicable", "n/a"),
    )]
    old[comparison_column] = ", ".join([status(new), *parts])
    changed = [f"{label} {kind}" for label, changes in movement.items()
               for kind, classes in changes.items() if name in classes]
    delta.append({
        "Class":name, "Pre-b18 build":status(old), "Post-b18 build":status(new),
        "Pre-b18 executed":old["Tests executed"], "Post-b18 executed":new["Tests executed"],
        "Pre-b18 passed":old["Passed"], "Post-b18 passed":new["Passed"],
        "Pre-b18 failed":old["Failed"], "Post-b18 failed":new["Failed"],
        "Post-b18 n/a":new["Not applicable"], "Movement":", ".join(changed),
    })
    if status(new) != "built":
        directory = scratch / "lime-classes" / name
        path = directory / ("prepare.log" if new["Prepare exit"] != "0" else "build.log")
        lines = path.read_text(errors="replace").splitlines()
        diagnostic = next((line for line in lines if re.search(r"characters \d+|Error:|timeout after", line, re.I)
                           and "Warning" not in line and "Called from" not in line), "")
        failures.append({"Class":name, "Status":status(new), "Diagnostic":diagnostic})

write_table(baseline_path, columns, before.values())
write_table(out / "classes.tsv", current_columns, after.values())
write_table(out / "class-movement.tsv", list(delta[0]), delta)
write_table(out / "build-failures.tsv", ["Class", "Status", "Diagnostic"], failures)
shutil.copytree(scratch / "lime-classes", out / "classes", dirs_exist_ok=True)
shutil.copy2(scratch / "progress.log", out)
shutil.copytree(scratch / "logs", out / "logs", dirs_exist_ok=True)
report = {"before":metrics(before), "after":metrics(after), "movement":movement}
(out / "totals.json").write_text(json.dumps(report, indent=2) + "\n")
for k, value in report["before"].items():
    print(k, value, "->", report["after"][k])
for k, changes in movement.items():
    print(k, {kind:len(classes) for kind, classes in changes.items()})
print("OpenGLTest", after["graphics.OpenGLTest"])
