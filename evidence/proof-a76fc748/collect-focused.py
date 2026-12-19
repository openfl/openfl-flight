import csv
import json
from pathlib import Path
import shutil

scratch = Path(__file__).resolve().parent
evidence = scratch.parent.parent / "evidence"
out = evidence / "proof-a76fc748"

def table(path, columns, rows):
    with path.open("w", newline="") as stream:
        writer = csv.writer(stream, delimiter="\t", lineterminator="\n")
        writer.writerow(columns)
        writer.writerows(rows)

def read_json(path):
    return json.loads(path.read_text())

logs = out / "logs"
logs.mkdir(exist_ok=True)
for entry in (scratch / "logs").iterdir():
    if entry.name.startswith(("9.", "cold-", "lime-", "suites-")):
        shutil.copy2(entry, logs)

lime_table = scratch / "classes.tsv"
if lime_table.is_file():
    shutil.copy2(lime_table, out / "lime-net.tsv")
    shutil.copy2(scratch / "progress.log", out / "lime-progress.log")
    shutil.copytree(scratch / "lime-classes", out / "lime-classes", dirs_exist_ok=True)
    with lime_table.open(newline="") as stream:
        results = list(csv.DictReader(stream, delimiter="\t"))
    assert len(results) == 11 and sum(row["Class"].startswith("net.HTTPRequestTransferTest") for row in results) == 5
    assert any(row["Class"] == "app.FutureTest" for row in results)
    for row in results:
        print("Lime", row["Class"], row["Build exit"], row["Run exit"], row["Passed"], row["Tests executed"])

pairs, unexpected = [], []
for edition in ("9.5.2", "9.6.0-dev"):
    for route in ("flight-sdl-hl", "flight-sdl-cpp", "flight-chromium"):
        lane = f"{edition}-{route}"
        if not (scratch / "logs" / f"{lane}.exit").exists():
            continue
        matrix = scratch / "matrix" / lane
        destination = out / "matrix" / lane
        destination.mkdir(parents=True, exist_ok=True)
        source = matrix / "results.json"
        shutil.copy2(source, destination)
        projects = read_json(source)["projects"]
        expected = {"socket", "urlloader", "urlrequest"}
        if edition == "9.6.0-dev" and route != "flight-chromium":
            expected.add("utils")
        assert set(projects) == expected
        for project, result in projects.items():
            build_log = destination / project
            build_log.mkdir(exist_ok=True)
            for file in (matrix / project).glob("*.log"):
                shutil.copy2(file, build_log)
            comparison = result.get("comparison") or {}
            failures = comparison.get("failures") or {}
            pairs.append((lane, project, result.get("buildExit"), result.get("runtimeExit"),
                          result.get("reported"), comparison.get("passed"), comparison.get("total"),
                          len(comparison.get("notApplicable") or {}), len(failures)))
            for case, detail in failures.items():
                unexpected.append((lane, project, case, json.dumps(detail)))
            print("OpenFL", *pairs[-1])
table(out / "openfl-net-paired.tsv", ("Lane", "Project", "Build exit", "Run exit", "Reported",
                                    "Paired passes", "Paired total", "N/A", "Unexpected"), pairs)
table(out / "openfl-net-unexpected.tsv", ("Lane", "Project", "Case", "Detail"), unexpected)
