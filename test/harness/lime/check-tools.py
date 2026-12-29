#!/usr/bin/env python3
"""Record and compare Lime 8.4.0's tools tests (check-tools.sh output).

  check-tools.py record <stock log> <stock json>    the tests a stock run ran, and those it failed
  check-tools.py compare <stock json> <log>          fails on a stock-passing test that fails or did not run,
                                                     unless tools-not-applicable.json lists it
"""
import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
NOT_APPLICABLE = HERE / "tools-not-applicable.json"


def parse(log):
    """The tests the run started, and those its report lists as not passing, with the first line of why."""
    text = Path(log).read_text(errors="replace")
    ran = sorted(set(re.findall(r"^Running (\S+)$", text, re.M)))
    failing = {}
    report = re.search(r"^results: .*$", text, re.M)
    if report and "ALL TESTS OK" not in report.group(0):
        lines = text[report.end():].splitlines()
        group = None
        for index, line in enumerate(lines):
            if re.fullmatch(r"[A-Za-z_][\w.]*", line):
                group = line
                continue
            match = re.fullmatch(r"  (\w+): (.*)", line)
            if group and match:
                why = lines[index + 1].strip() if index + 1 < len(lines) else ""
                failing[f"{group}.{match.group(1)}"] = f"{match.group(2).strip()}: {why}"[:300]
    return ran, failing, report is not None


def main():
    if len(sys.argv) != 4 or sys.argv[1] not in ("record", "compare"):
        print(__doc__, file=sys.stderr)
        return 2
    if sys.argv[1] == "record":
        ran, failing, finished = parse(sys.argv[2])
        if not finished:
            print("The stock run did not finish (no results line)", file=sys.stderr)
            return 1
        record = {"lime": "8.4.0 (2cc15bca), tests/tools built as tests/tools/test.hxml builds them",
                  "tests": ran, "failing": sorted(failing)}
        Path(sys.argv[3]).write_text(json.dumps(record, indent=2) + "\n")
        print(f"Recorded {len(ran)} tests, {len(failing)} failing on stock")
        return 0
    stock = json.loads(Path(sys.argv[2]).read_text())
    ran, failing, finished = parse(sys.argv[3])
    not_applicable = {entry["case"]: entry["reason"] for entry in json.loads(NOT_APPLICABLE.read_text())}
    unknown = sorted(set(not_applicable) - set(stock["tests"]))
    gated = [test for test in stock["tests"] if test not in stock["failing"] and test not in not_applicable]
    ran = set(ran)
    broken = [(test, failing[test]) for test in gated if test in failing]
    silent = [test for test in gated if test not in ran]
    newly_passing = sorted(test for test in not_applicable if test in ran and test not in failing)
    print(f"Lime tools tests: {len(gated)} stock-passing tests gated, {len(not_applicable)} not applicable, "
          f"{len(stock['failing'])} failing on stock; this run ran {len(ran)}"
          + ("" if finished else " and did not finish"))
    for test, why in broken:
        print(f"- Fails here, passes on stock: {test} — {why}")
    for test in silent:
        print(f"- Did not run here, passes on stock: {test}")
    for test in unknown:
        print(f"- tools-not-applicable.json names a test stock does not have: {test}")
    for test in newly_passing:
        print(f"- Note: not-applicable {test} passed here; remove it from tools-not-applicable.json")
    return 1 if broken or silent or unknown or not finished else 0


if __name__ == "__main__":
    sys.exit(main())
