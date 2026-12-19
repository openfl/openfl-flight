import csv
import json
from pathlib import Path
import shutil

scratch = Path(__file__).resolve().parent
evidence = scratch.parent.parent / "evidence"
out = evidence / "proof-d754c732"

def read_table(path):
    with path.open(newline="") as stream:
        reader = csv.DictReader(stream, delimiter="\t")
        return reader.fieldnames, list(reader)

def write_table(path, columns, rows):
    with path.open("w", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=columns, delimiter="\t", lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)

def read_json(path):
    return json.loads(path.read_text())

shutil.copytree(scratch / "logs", out / "logs", dirs_exist_ok=True)
if (scratch / "classes.tsv").exists():
    base = evidence / "proof-lime84-precffi/classes.tsv"
    _, current = read_table(scratch / "classes.tsv")
    assert len(current) == 5
    columns, before = read_table(base)
    baseline = {r["Class"]:r for r in before}
    assert set(row["Class"] for row in current) <= baseline.keys()
    column = "Post-b18 d754c732"
    for row in current:
        count = f'{row["Passed"]}/{row["Tests executed"]} passed'
        if row["Compiled"] != "True":
            count = f'build incomplete (prepare {row["Prepare exit"]}, build {row["Build exit"]})'
        elif row["Printed No tests executed"] == "True":
            count = "no tests executed"
        elif row["Suite complete"] != "True":
            count = f'incomplete (run exit {row["Run exit"]}, {count})'
        baseline[row["Class"]][column] = f'{count}, run exit {row["Run exit"] or "n/a"}, {row["Setup failures"]} setup failures'
    updated_columns = list(columns)
    if column not in updated_columns:
        updated_columns.append(column)
    write_table(base, updated_columns, before)
    selected_columns = ["Class", "Pre-b18 tests executed"] + [c for c in current[0] if c != "Class"]
    write_table(out / "lime-classes.tsv", selected_columns, [
        {**r, "Pre-b18 tests executed":baseline[r["Class"]]["Tests executed"]} for r in current
    ])
    shutil.copytree(scratch / "lime-classes", out / "lime-classes", dirs_exist_ok=True)
    for row in current:
        print("Lime", row["Class"], baseline[row["Class"]][column])

lane = "9.6.0-dev-flight-sdl-hl"
matrix = scratch / "matrix" / lane
if (matrix / "results.json").exists():
    old_path = evidence / "proof-4dadb6ed/matrix" / lane / "results.json"
    old = read_json(old_path)["projects"]["stage3d"]
    results = read_json(matrix / "results.json")["projects"]
    assert set(results) == {"stage3d"}
    new = results["stage3d"]
    stages = out / "stage3d"
    stages.mkdir(exist_ok=True)
    shutil.copy2(matrix / "results.json", stages)
    for file in (matrix / "stage3d").glob("*.log"):
        shutil.copy2(file, stages)
    for label, row in (("previous", old), ("current", new)):
        comparison = row.get("comparison") or {}
        print("Stage3D", label, row["buildExit"], row.get("runtimeExit"),
              comparison.get("passed"), comparison.get("total"),
              comparison.get("expectedDivergent"), comparison.get("failures"))
    before, after = ({case["id"]: case["status"] for case in row["cases"]} for row in (old, new))
    write_table(stages / "case-delta.tsv", ["Case", "Previous", "Current"], [
        {"Case":key, "Previous":before.get(key, "missing"), "Current":after.get(key, "missing")}
        for key in sorted(before.keys() | after.keys()) if before.get(key) != after.get(key)
    ])

if (scratch / "logs/gate-final.exit").exists():
    src = scratch / "gate-final-steps.tsv"
    columns, steps = read_table(src)
    _, earlier = read_table(evidence / "proof-74bfde23/gate-steps.tsv")
    assert [int(step["Step"]) for step in steps] == list(range(1, 219))
    assert [step["Source line"] for step in steps] == [step["Source line"] for step in earlier]
    shutil.copy2(src, out / "gate-steps.tsv")
    shutil.copytree(scratch / "gate-final-steps", out / "gate-steps", dirs_exist_ok=True)
    report_columns = ["Step", "Source line", "Previous exit", "Current exit", "Log"]
    paired = [
        {"Step":new["Step"], "Source line":new["Source line"], "Previous exit":old["Exit"],
         "Current exit":new["Exit"], "Log":new["Log"]} for old, new in zip(earlier, steps)
    ]
    write_table(out / "gate-paired.tsv", report_columns, paired)
    failures = [row for row in paired if row["Current exit"] != "0"]
    write_table(out / "gate-failures.tsv", report_columns, failures)
    print("Gate", len(steps) - len(failures), "/", len(steps), failures)
