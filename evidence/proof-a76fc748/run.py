from concurrent.futures import ThreadPoolExecutor, as_completed
import csv
import json
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess

root = Path(__file__).resolve().parent
product = root / "product"
suite = product / "test/harness/lime"
vendor = suite / "vendor/lime-8.4.0-rc.1/tests/unit/src"
classes = sorted(set(re.findall(r"runner\.addCase\(new ([\w.]+Test)\(\)\);", (vendor / "TestMain.hx").read_text())))
selected = {"app.FutureTest", "net.CURLTest", "net.CURLMultiTest", "net.HTTPRequestResponseTest",
            "net.HTTPRequestTransferTest", "net.HTTPRequestMethodsTest", "net.HTTPRequestRedirectTest"}
classes = [name for name in classes if name in selected]
assert set(classes) == selected
not_applicable = {
    row["case"]: row["reason"] for row in json.loads((suite / "not-applicable.json").read_text())
}

deps = Path(os.environ["UNIT_DEPENDENCIES"])
libraries = {
    "lime": product / "lime",
    "flighthost": product / "host",
    "flight": Path(os.environ["FLIGHT_DESKTOP_HAXELIB"]),
    "utest": suite / "vendor/utest-1.13.2",
    "hxcpp": Path(os.environ["HXCPP_HAXELIB"]),
}
for library in ("hxp", "format"):
    libraries[library] = next((deps / library).rglob("haxelib.json")).parent

def run(command, cwd, env, log, timeout):
    with log.open("w") as output:
        process = subprocess.Popen(command, cwd=cwd, env=env, stdout=output, stderr=subprocess.STDOUT, start_new_session=True)
        try:
            return process.wait(timeout=timeout)
        except subprocess.TimeoutExpired:
            os.killpg(process.pid, signal.SIGKILL)
            process.wait()
            output.write(f"\nVerification timeout after {timeout} seconds.\n")
            return 124

def work(name, repetition=1):
    label = name if repetition == 1 else f"{name}-run-{repetition}"
    project = root / "work" / label
    project.mkdir(parents=True)
    logs = root / "lime-classes" / label
    logs.mkdir(parents=True)
    temporary = project / "tmp"
    temporary.mkdir()
    registry = project / ".haxelib"
    registry.mkdir()
    for library, location in libraries.items():
        entry = registry / library
        entry.mkdir()
        (entry / ".dev").write_text(str(location) + "\n")
    env = dict(os.environ, HAXELIB_PATH=str(registry), TMPDIR=str(temporary), XDG_DATA_HOME=str(project / "xdg"))
    source = (vendor / Path(*name.split(".")).with_suffix(".hx")).read_text()
    guarded = bool(re.search(r"(?m)^\s*#(?:if|elseif)\s+[^\n]*\blime_cffi\b", source))
    prepare = run(["python3", str(suite / "check-unit.py"), "prepare", str(project), "--classes", "^" + re.escape(name) + "$"],
                  project, env, logs / "prepare.log", 30)
    build = run(["haxelib", "run", "lime", "build", "linux", "-hl", "-release", "-Dtravis"],
                project, env, logs / "build.log", 120) if prepare == 0 else None
    compiled = build == 0 and (project / "bin/hl/bin/app.hl").is_file()
    runtime = None
    complete = False
    no_tests = False
    records = []
    if compiled:
        binary = project / "bin/hl/bin"
        env["LD_LIBRARY_PATH"] = str(binary) + ":" + env["LD_LIBRARY_PATH"]
        runtime = run(["xvfb-run", "-a", "./TestMain"], binary, env, logs / "run.log", 95)
        text = (logs / "run.log").read_text(errors="replace")
        no_tests = "no tests executed" in text.lower()
        active_case = None
        for line in text.splitlines():
            if line.startswith("Running "):
                active_case = line.removeprefix("Running ")
            if line.startswith("LIME_UNIT "):
                try:
                    row = json.loads(line[len("LIME_UNIT "):])
                except json.JSONDecodeError:
                    # A failed string assertion can contain bytes that truncate the
                    # JSON reporter's detail. Confirm the method in the text report.
                    method = active_case.rsplit(".", 1)[-1] if active_case else ""
                    if not method or not re.search(r"(?m)^  " + re.escape(method) + r": FAILURE", text):
                        raise
                    row = {"id":active_case, "state":"fail",
                           "detail":["Truncated JSON assertion; utest text report confirms failure.", line]}
                if row.get("complete"):
                    complete = True
                else:
                    records.append(row)
    results = {}
    for record in records:
        old = results.get(record["id"])
        if old is None or old["state"] != "fail":
            results[record["id"]] = record
    tests = [r for key, r in results.items() if key.rsplit(".", 1)[-1].startswith(("test", "spec"))]
    passed = sum(r["state"] == "pass" for r in tests)
    failed = sum(r["state"] == "fail" for r in tests)
    skipped = sum(r["state"] == "skip" for r in tests)
    setup_failures = sum(r["state"] == "fail" for r in results.values()) - failed
    exclusions = {case: reason for case, reason in not_applicable.items()
                  if case.rsplit(".", 1)[0] == name}
    assert not exclusions.keys() & results.keys(), (name, exclusions.keys() & results.keys())
    record = (label, guarded, compiled, prepare, build, runtime, complete, no_tests, passed + failed, passed, failed, skipped, setup_failures, len(exclusions))
    (logs / "outcome.json").write_text(json.dumps({"record": record, "cases": records, "notApplicable": exclusions}, indent=2) + "\n")
    shutil.rmtree(project)
    return record

results = []
with ThreadPoolExecutor(max_workers=6) as pool:
    jobs = {pool.submit(work, name): name for name in classes}
    for future in as_completed(jobs):
        row = future.result()
        results.append(row)
        print(len(results), "/", len(classes), row, flush=True)
for repetition in range(2, 6):
    row = work("net.HTTPRequestTransferTest", repetition)
    results.append(row)
    print("Transfer repeat", repetition, row, flush=True)
with (root / "classes.tsv").open("w", newline="") as output:
    writer = csv.writer(output, delimiter="\t", lineterminator="\n")
    writer.writerow(("Class", "Has lime_cffi guard", "Compiled", "Prepare exit", "Build exit", "Run exit",
                     "Suite complete", "Printed No tests executed", "Tests executed", "Passed", "Failed", "Skipped reports", "Setup failures", "Not applicable"))
    writer.writerows(sorted(results))
assert len(classes) == 7 and len(results) == 11
