import csv
import json
import re
import runpy
import shutil
from collections import Counter
from pathlib import Path

scratch = Path(__file__).resolve().parent
logs = scratch / "logs"
out = scratch.parent.parent / "evidence/proof-9b5c1521"
(out / "logs").mkdir(parents=True, exist_ok=True)
harness = runpy.run_path(str(scratch / "product/test/harness/lime/check-unit.py"))
pattern = harness["ENVIRONMENT_SKIP"]
methods = []
run_rows = []
class_counts = {}
selected_cases = dict(re.findall(r"  ([\w-]+)\) selected='([^']+)'", (scratch / "unit.sh").read_text()))
upstream_main = harness["UPSTREAM"] / "src/TestMain.hx"
source_classes = dict(harness["source_cases"](upstream_main.read_text()))
for group, runtime in (("focused", "hl"), ("focused", "cpp"), ("regression", "hl"),
                       ("regression-available", "hl")):
    lane = f"unit-{group}-{runtime}"
    stage_status = {}
    for path in logs.glob(f"{lane}-*"):
        shutil.copy2(path, out / "logs")
        if path.suffix == ".exit":
            stage_status[path.stem.removeprefix(lane + "-")] = path.read_text().strip()
    for name in source_classes:
        if re.search(selected_cases[group], name):
            class_counts[(group, runtime, name)] = Counter()
    if group == "regression":
        continue
    raw = logs / f"{lane}-run.log"
    if not raw.exists():
        continue
    text = raw.read_text(errors="replace")
    complete = 'LIME_UNIT {"complete":true}' in text
    outcomes = {}
    if complete:
        outcomes = harness["records"](raw)
    else:
        current = None
        reasons = []
        for line in text.splitlines():
            if line.startswith("Running "):
                current = line.removeprefix("Running ").strip()
                reasons = []
            match = pattern.search(line)
            if match and current:
                reasons.append(match[1])
            if line.startswith("LIME_UNIT "):
                result = json.loads(line.removeprefix("LIME_UNIT "))
                name = result.get("id")
                if name:
                    if result["state"] == "pass" and name == current and reasons:
                        result.update(state="skip", detail=list(dict.fromkeys(reasons)))
                    if outcomes.get(name, {}).get("state") != "fail":
                        outcomes[name] = result
    counts = Counter()
    for name, result in sorted(outcomes.items()):
        method = name.rsplit(".", 1)[-1]
        if method.startswith(("test", "spec")):
            state = result["state"]
            counts[state] += 1
            class_key = (group, runtime, name.rsplit(".", 1)[0])
            class_counts.setdefault(class_key, Counter())[state] += 1
            methods.append([group, runtime, name, state, json.dumps(result.get("detail", []), ensure_ascii=False)])
    assertion_counts = []
    for key in ("assertations", "successes", "failures", "errors", "warnings"):
        matches = re.findall(rf"^{key}: (\d+)$", text, re.MULTILINE)
        assertion_counts.append(matches[-1] if matches else "")
    row = [group, runtime, stage_status.get("build", ""), stage_status.get("run", ""), complete,
           sum(counts.values()), counts["pass"], counts["fail"], counts["skip"], *assertion_counts]
    run_rows.append(row)
    print("\t".join(str(value) for value in row))
compile_errors = set((scratch / "regression-compile-errors.txt").read_text().splitlines())
regression_class_rows = []
for name, declarations in sorted(source_classes.items()):
    if not re.search(selected_cases["regression"], name):
        continue
    counters = class_counts.get(("regression-available", "hl", name), Counter())
    status = "Compile error" if name in compile_errors else "Reported" if counters else "No method reported"
    regression_class_rows.append((name, len(declarations), status, counters["pass"], counters["fail"], counters["skip"]))
tables = (
    ("lime-regression-classes.tsv", ("Class", "Method declarations", "Status", "Pass", "Fail", "Skip"),
     regression_class_rows),
    ("lime-methods.tsv", ("Group", "Runtime", "Method", "Outcome", "Detail"), methods),
    ("lime-classes.tsv", ("Group", "Runtime", "Class", "Pass", "Fail", "Skip"),
     [(*key, count["pass"], count["fail"], count["skip"]) for key, count in sorted(class_counts.items()) if key[0] == "focused"]),
    ("lime-summary.tsv", ("Group", "Runtime", "Build exit", "Run exit", "Complete",
                          "Methods", "Pass", "Fail", "Skip", "Assertions", "Successes",
                          "Assertion failures", "Errors", "Warnings"), run_rows),
)
for file, headings, rows in tables:
    with (out / file).open("w", newline="") as stream:
        writer = csv.writer(stream, delimiter="\t", lineterminator="\n")
        writer.writerow(headings)
        writer.writerows(rows)
