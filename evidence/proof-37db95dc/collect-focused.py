from collections import Counter
import csv
import json
import re
from pathlib import Path
import shutil

root = Path(__file__).resolve().parent
repo = root.parent.parent
out = repo / "evidence/proof-37db95dc"

def write_table(name, headings, rows):
    target = out / name
    target.parent.mkdir(exist_ok=True, parents=True)
    with target.open("w", newline="") as stream:
        writer = csv.writer(stream, delimiter="\t", lineterminator="\n")
        writer.writerow(headings)
        writer.writerows(rows)

def get_results(path):
    outcomes = {}
    complete = False
    running = None
    traces = {}
    skip = re.compile(
        r"^.*?\.hx:\d+: ((?!(?:This OpenAL |The two windows' framebuffers )).+, so .+"
        r" (?:were|was) not (?:tested|measured)|No network to check .+)\s*$"
    )
    for line in path.read_text(errors="replace").splitlines():
        if line.startswith("Running "):
            running = line.removeprefix("Running ").strip()
        if not line.startswith("LIME_UNIT "):
            reason = skip.search(line)
            if running and reason:
                traces.setdefault(running, []).append(reason[1])
            continue
        result = json.loads(line.removeprefix("LIME_UNIT "))
        if result.get("state") == "pass" and result["id"] in traces:
            result = {**result, "state": "skip", "detail": traces[result["id"]]}
        if result.get("complete"):
            complete = True
        elif result["id"] not in outcomes or outcomes[result["id"]]["state"] != "fail":
            outcomes[result["id"]] = result
    return complete, outcomes

for item in (root / "logs").iterdir():
    if item.name.startswith(("unit-", "flixel-", "link-", "rebuild")):
        shutil.copy2(item, out / "logs")
classes = []
failures = []
groups = []
lanes = [("hl", group, "initial") for group in ("system", "concurrency")]
lanes += [("cpp", group, attempt) for group in ("window", "fullscreen", "compositor", "order")
          for attempt in ("initial", "private-cache")]
for lane, group, attempt in lanes:
        label = f"unit-{group}-{lane}" + ("-retry" if attempt == "private-cache" else "")
        marker = root / "logs" / f"{label}-launch.exit"
        if not marker.exists():
            continue
        build = root / "logs" / f"{label}-build.exit"
        run = root / "logs" / f"{label}-run.exit"
        source = root / "logs" / f"{label}-run.log"
        built = int(build.read_text()) if build.exists() else None
        ran = int(run.read_text()) if run.exists() else None
        complete, recorded = get_results(source) if source.exists() else (False, {})
        counts = {}
        for name, row in recorded.items():
            test_class, method = name.rsplit(".", 1)
            if method.startswith(("test", "spec")):
                counts.setdefault(test_class, Counter())[row["state"]] += 1
            if row["state"] in {"fail", "skip"}:
                failures.append((lane, group, attempt, name, json.dumps(row["detail"], ensure_ascii=False)))
        for name, count in sorted(counts.items()):
            classes.append((lane, group, attempt, name, count["pass"], count["fail"], count["skip"]))
        total = sum(counts.values(), Counter())
        groups.append((lane, group, attempt, built, ran, complete, total["pass"], total["fail"], total["skip"]))
        print("Lime", groups[-1])
write_table("lime-groups.tsv", ("Lane","Group","Attempt","Build exit","Run exit","Completion","Passed","Failed","Skipped"), groups)
write_table("lime-classes.tsv", ("Lane","Group","Attempt","Class","Passed","Failed","Skipped"), classes)
write_table("lime-diagnostics.tsv", ("Lane","Group","Attempt","Method","Detail"), failures)

for lane in ("openfl-flight-web-first", "openfl-flight-web-second",
             "stock-openfl-web-quiet", "openfl-flight-web-quiet"):
    exit_marker = root / f"{lane}.exit"
    if not exit_marker.exists():
        continue
    bundle = root / "runs" / lane
    result = bundle / "result.json"
    shutil.copy2(root / f"{lane}.log", out)
    shutil.copy2(exit_marker, out)
    if not result.is_file():
        print("Flixel", lane, "no result, exit", exit_marker.read_text().strip())
        continue
    entries = json.loads(result.read_text())
    shutil.copy2(result, out / f"{lane}.json")
    rows = []
    for e in entries:
        comparison = e.get("comparison") or {}
        rows.append((e["name"], e["reference"]["result"], e["candidate"]["result"], comparison.get("result"),
                     comparison.get("changedPixels"), comparison.get("detail") or (next((e[side].get("detail") for side in ("reference", "candidate") if e[side]["result"] != "PASS"), None) if not comparison else None)))
        if comparison.get("result") != "PASS" or e["name"] == "BlendModeShaders":
            for side in ("reference", "candidate"):
                source = e[side].get("logDirectory")
                if source is not None:
                    directory = out / "flixel" / lane / e["name"] / side
                    directory.mkdir(exist_ok=True, parents=True)
                    for file in (bundle / source).glob("gate-*"):
                        if file.is_file() and file.suffix in (".png",".txt",".json",".log"):
                            shutil.copy2(file, directory)
    write_table(f"{lane}.tsv", ("Demo","Reference","Candidate","Artwork","Changed pixels","Detail"), rows)
    print("Flixel", lane, len(rows), Counter(row[1:4] for row in rows), "exit", exit_marker.read_text().strip())
