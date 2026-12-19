import csv
import json
from pathlib import Path
import shutil

p = Path(__file__).resolve().parent
evidence = p.parent.parent / "evidence"
out = evidence / "proof-5357b898"
logs = out / "logs"
logs.mkdir(exist_ok=True)

def table(file, headings, data):
    with file.open("w", newline="") as stream:
        writer = csv.writer(stream, delimiter="\t", lineterminator="\n")
        writer.writerow(headings)
        writer.writerows(data)

def read_results(path):
    result = {}
    complete = False
    for line in path.read_text(errors="replace").splitlines():
        if not line.startswith("LIME_UNIT "):
            continue
        row = json.loads(line.removeprefix("LIME_UNIT "))
        if row.get("complete"):
            complete = True
        elif row["id"] not in result or result[row["id"]]["state"] != "fail":
            result[row["id"]] = row
    return result, complete

for log in (p/"logs").iterdir():
    if log.name.startswith(("image-", "9.5.2-", "suites-", "rebuild")):
        shutil.copy2(log, logs)
rows = []
expected = {
    "ImageDecodeOutputTest", "ImageEncodeOutputTest", "ImageDecodeBufferTest",
    "ImageCodecTest", "ImageOperationOutputTest",
}
for lane, selected in (("cpp", expected), ("chromium", {"ImagePixelTest"}), ("hl", expected | {"ImagePixelTest"})):
    for name in sorted(selected):
        if lane == "hl":
            source = p/"lime-classes"/f"graphics.{name}"/"outcome.json"
            if not source.exists():
                continue
            result = json.loads(source.read_text())
            exit_status = result["record"][5]
            complete = result["record"][6]
            cases = {r["id"]:r for r in result["cases"]}
        else:
            path = p/"logs"/f"image-{lane}-run.log"
            marker = p/"logs"/f"image-{lane}-run.exit"
            if not marker.exists():
                continue
            cases, complete = read_results(path)
            exit_status = int(marker.read_text())
        count = {k:0 for k in ("pass", "fail", "skip")}
        for case, row in cases.items():
            if case.startswith(f"graphics.{name}.") and case.rsplit(".",1)[-1].startswith(("test","spec")):
                count[row["state"]] += 1
        rows.append((lane, name, complete, exit_status, count["pass"], count["fail"], count["skip"]))
for row in rows:
    print("Image", *row)
table(out/"image-results.tsv", ("Lane","Class","Complete","Run exit","Passed","Failed","Skipped"), rows)

lane = "9.5.2-flight-lime-chromium"
src = p/"matrix"/lane
if (p/"logs"/f"{lane}.exit").exists() and (src/"results.json").exists():
    destination = out/"matrix"/lane
    destination.mkdir(exist_ok=True, parents=True)
    shutil.copy2(src/"results.json", destination)
    projects = json.loads((src/"results.json").read_text())["projects"]
    previous = json.loads((evidence/"proof-74bfde23/matrix"/lane/"results.json").read_text())["projects"]
    assert set(projects) == set(previous)
    comparisons = []
    for name, project in sorted(projects.items()):
        old = previous[name].get("comparison") or {}
        new = project.get("comparison") or {}
        comparisons.append((name, previous[name]["buildExit"], project["buildExit"], project.get("runtimeExit"),
                            old.get("passed"), old.get("total"), new.get("passed"), new.get("total")))
        for log in (src/name).glob("*.log"):
            (destination/name).mkdir(exist_ok=True)
            shutil.copy2(log, destination/name/log.name)
    print("Stock over lime-flight Chromium:", sum(r[2]==0 for r in comparisons), "built,",
          sum(r[6] or 0 for r in comparisons), "/", sum(r[7] or 0 for r in comparisons), "paired")
    table(out/"stock-chromium-paired.tsv", ("Project","Previous build","Current build","Current run",
          "Previous passed","Previous total","Current passed","Current total"), comparisons)
