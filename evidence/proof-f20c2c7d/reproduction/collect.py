import csv
import json
import re
import runpy
import shutil
from collections import Counter
from pathlib import Path

root = Path(__file__).resolve().parent
out = root.parents[1] / "repo/evidence/proof-f20c2c7d"
(out / "logs").mkdir(parents=True, exist_ok=True)
for path in (root / "logs").iterdir():
    if not path.is_file():
        continue
    destination = out / "logs" / path.name
    if path.name == "flixel-linux-stock-openfl.log":
        raw = path.read_bytes()
        if b"\0" in raw:
            destination.write_bytes(
                b"[The launch log was truncated by a redundant launcher. Counts come from result.json.]\n"
                + raw.replace(b"\0", b""))
            continue
    shutil.copy2(path, destination)

def table(name, headings, rows):
    with (out / name).open("w", newline="") as stream:
        writer = csv.writer(stream, delimiter="\t", lineterminator="\n")
        writer.writerow(headings)
        writer.writerows(rows)

harness = runpy.run_path(str(root / "product/test/harness/lime/check-unit.py"))
totals, methods = [], []
for group in ("legacy", "regression", "text", "curl", "storage", "webview", "videobytes", "frameloop", "audioinput", "resourceleak", "audioinput-optin"):
    for lane in ("hl", "cpp", "web"):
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

flixel_totals = []
flixel_controls = []
for lane in ("html5-stock-openfl", "html5-openfl-flight", "linux-stock-openfl", "linux-openfl-flight"):
    base = root / "flixel-runs" / (lane + "-hl" if lane.startswith("linux-") else lane)
    source = base / "result.json"
    if not source.is_file():
        continue
    cases = [(base, case) for case in json.loads(source.read_text())]
    if lane.startswith("linux-"):
        cpp_base = base.with_name(lane + "-cpp")
        cpp_source = cpp_base / "result.json"
        if cpp_source.is_file():
            cases = [(folder, case) for folder, case in cases if case.get("runtime") == "hl"]
            tail_base = base.with_name(lane + "-cpp-tail")
            tail_source = tail_base / "result.json"
            cpp_cases = {(case["name"], case["host"]): (cpp_base, case)
                         for case in json.loads(cpp_source.read_text())}
            if tail_source.is_file():
                for case in json.loads(tail_source.read_text()):
                    cpp_cases.setdefault((case["name"], case["host"]), (tail_base, case))
            for resume in sorted(base.parent.glob(lane + "-cpp-resume-*")):
                resume_result = resume / "result.json"
                if resume_result.is_file():
                    for case in json.loads(resume_result.read_text()):
                        cpp_cases[(case["name"], case["host"])] = (resume, case)
            cases += list(cpp_cases.values())
    (out / f"flixel-{lane}.json").write_text(json.dumps([case for _, case in cases], indent=2) + "\n")
    rows = []
    for folder, case in cases:
        demo = case.get("demo", case.get("name", "unknown"))
        reference = case.get("reference", {})
        candidate = case.get("candidate", {})
        comparison = case.get("comparison") or {}
        rows.append((case.get("host", ""), case.get("runtime", ""), demo, reference.get("result", ""), candidate.get("result", ""),
                     comparison.get("result", ""), comparison.get("checkedChangedPixels", comparison.get("changedPixels", "")),
                     candidate.get("detail", ""), comparison.get("detail", "")))
        for side, block in (("reference", reference), ("candidate", candidate)):
            if block.get("result") == "PASS" or not block.get("logDirectory"):
                continue
            logs = folder / block["logDirectory"]
            for log in sorted(logs.glob("gate-*.log")):
                target = out / "flixel-failures" / lane / side / logs.name
                target.mkdir(parents=True, exist_ok=True)
                shutil.copy2(log, target / log.name)
    table(f"flixel-{lane}.tsv",
          ("Host", "Runtime", "Demo", "Reference", "Candidate", "Artwork", "Difference", "Build or runtime detail", "Comparison detail"),
          rows)
    for host, runtime in sorted({row[:2] for row in rows}):
        cases = [row for row in rows if row[:2] == (host, runtime)]
        candidate_counts = Counter(row[4] for row in cases)
        artwork_counts = Counter(row[5] for row in cases)
        flixel_totals.append((lane, host, runtime, len(cases),
                              sum(row[3] == "PASS" for row in cases), candidate_counts["PASS"],
                              artwork_counts["PASS"], artwork_counts["KNOWN DIVERGENCE"],
                              json.dumps(candidate_counts, sort_keys=True)))
    if lane.startswith("html5-"):
        wanted = {"FlxBitmapText", "MosaicEffect", "BlendModeShaders", "BlendModes"}
        flixel_controls.extend((lane, *row[2:]) for row in rows if row[2] in wanted)
table("flixel-summary.tsv",
      ("Lane", "Host", "Runtime", "Demos", "Reference pass", "Candidate pass", "Artwork pass", "Known divergence",
       "Candidate counts"), flixel_totals)
table("flixel-browser-controls.tsv",
      ("Lane", "Demo", "Reference", "Candidate", "Artwork", "Checked pixel fraction", "Runtime detail", "Comparison detail"),
      flixel_controls)

for names in ("nativewindow-*", "as3-starling"):
    for directory in sorted(root.glob(names)):
        for result_name in ("results.json", "result.json"):
            source = directory / result_name
            if source.is_file():
                shutil.copy2(source, out / f"{directory.name}.json")

browser_catalog = root / "catalog-browser" / "result.json"
if browser_catalog.is_file():
    shutil.copy2(browser_catalog, out / "catalog-browser.json")
