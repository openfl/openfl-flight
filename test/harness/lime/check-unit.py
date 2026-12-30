#!/usr/bin/env python3
"""Prepare a Lime 8.4 utest project and compare recorded test outcomes."""

import argparse
import importlib.util
from collections import Counter, defaultdict
from html import escape
import json
from pathlib import Path
import re
import shutil
import sys


HERE = Path(__file__).resolve().parent
UPSTREAM = HERE / "vendor/lime-8.4.0/tests/unit"
# lime-flight's own cases, beside Lime's: behaviour stock gets right in its own backend that Lime's suite does not
# reach on lime-flight's. Candidate runs register the selected ones, and compare gates every one of their cases.
FLIGHT_CASES = HERE / "flight-cases"
FLIGHT_CASE_CLASSES = {".".join(path.relative_to(FLIGHT_CASES).with_suffix("").parts): path
                       for path in sorted(FLIGHT_CASES.rglob("*Test.hx"))}
# The OpenFL suite runner's method removal, shared rather than copied
sys.dont_write_bytecode = True
_suite_spec = importlib.util.spec_from_file_location("openfl_suite_run", HERE.parent / "openfl-suite/run.py")
SUITE = importlib.util.module_from_spec(_suite_spec)
_suite_spec.loader.exec_module(SUITE)
CASE = re.compile(r"runner\.addCase\(new ([\w.]+Test)\(\)\);")
CHILD_HOOK = re.compile(r"\t\tif \(!?([a-z]+\.[A-Za-z0-9]+Test)\.[A-Za-z]+\([^\n]*\)\)\n\t\t\{\n.*?\n\t\t\}\n", re.S)
TEST = re.compile(r"(?m)^\s*(?:public\s+)?function ((?:test|spec)\w*)\s*\(")
EXTERNAL = {
    "net.HTTPSTest.testAResetHandleTrustsWhatANewHandleTrusts",
    "net.HTTPSTest.testThePublicInternetIsTrusted",
    "net.WebSocketTest.testSecureWebSocketsTrustWhatHTTPRequestTrusts",
}
PREFIX = "LIME_UNIT "
# Cases that test Lime's internals, not its behaviour, and are not applicable on lime-flight (as the OpenFL
# suite's internal-tests.json). The candidate project leaves them out, and compare reports them as n/a.
NOT_APPLICABLE = {entry["case"]: entry["reason"] for entry in json.loads((HERE / "not-applicable.json").read_text())}
# Entries naming a test class rather than one of its cases
NOT_APPLICABLE_CLASSES = {case for case in NOT_APPLICABLE if case.rpartition(".")[2][:1].isupper()}
ENVIRONMENT_SKIP = re.compile(
    r"^.*?\.hx:\d+: ((?!(?:This OpenAL |The two windows' framebuffers )).+, so .+"
    r" (?:were|was) not (?:tested|measured)|No network to check .+)\s*$"
)


def records(filename):
    results = {}
    complete = False
    running = None
    skips = defaultdict(list)
    for line in filename.read_text(encoding="utf-8", errors="replace").splitlines():
        if line.startswith("Running "):
            running = line.removeprefix("Running ").strip()
        if not line.startswith(PREFIX):
            reason = ENVIRONMENT_SKIP.search(line)
            if running and reason:
                skips[running].append(reason[1])
            continue
        row = json.loads(line[len(PREFIX):])
        if row.get("complete") is True:
            complete = True
        else:
            reason = skips.pop(row["id"], [])
            if reason and row["state"] == "pass":
                row = {**row, "state": "skip", "detail": list(dict.fromkeys(reason))}
            results.setdefault(row["id"], []).append(row)
    if not complete:
        raise SystemExit(f"The suite did not report completion in {filename}.")
    return {name: next((row for row in outcomes if row["state"] == "fail"), outcomes[-1])
            for name, outcomes in results.items()}


def add_before(text, marker, addition):
    if text.count(marker) != 1:
        raise SystemExit(f"Pinned entry point no longer has exactly one {marker!r}.")
    return text.replace(marker, addition + marker)


def source_cases(main):
    for case in dict.fromkeys(CASE.findall(main)):
        path = UPSTREAM / "src" / Path(*case.split(".")).with_suffix(".hx")
        yield case, sorted(set(TEST.findall(path.read_text(encoding="utf-8"))))


def prepare(args):
    project = args.project.resolve()
    if project == UPSTREAM or project.is_relative_to(HERE / "vendor") or HERE.is_relative_to(project):
        raise SystemExit("Use a separate build directory for the generated test project.")
    main = (UPSTREAM / "src/TestMain.hx").read_text(encoding="utf-8")
    cases = dict(source_cases(main))
    selected = {case for case in cases if re.search(args.classes, case)}
    allowed = defaultdict(list)
    excluded = EXTERNAL.union(args.exclude)
    if args.stock_log:
        for name, row in records(args.stock_log).items():
            case = name.rpartition(".")[0]
            if row["state"] == "pass" and case in selected and name not in excluded:
                allowed[case].append(name)
        if not allowed:
            raise SystemExit("The baseline has no passing rows for the selected classes.")
        selected = set(allowed)
    else:
        omitted = "|".join(re.escape(name) for name in sorted(excluded))
        criteria = "^(?!(?:" + omitted + ")$)"
        main = add_before(main, "\t\t// A copy of the application started by TestChild", f"""\t\tif (!TestChild.isChild()) runner.globalPattern = new EReg({json.dumps(criteria)}, "");

""")

    flight_cases = [] if args.reference else [case for case in FLIGHT_CASE_CLASSES if re.search(args.classes, case)]
    if not selected and not flight_cases:
        raise SystemExit("No classes match the requested pattern.")

    # A class whose every case needs Lime's own backend (a not-applicable entry naming the class) is left out of the
    # candidate run, as its setup would not compile against lime-flight
    if not args.reference:
        selected -= NOT_APPLICABLE_CLASSES

    def case_entry(match):
        case = match[1]
        if case not in selected:
            return ""
        if not allowed:
            return match[0]
        pattern = "^(?:" + "|".join(re.escape(name) for name in sorted(allowed[case])) + ")$"
        return (f'runner.addCase(new {case}(), "setup", "teardown", "test", '
                f'TestChild.isChild() ? null : new EReg({json.dumps(pattern)}, ""));')

    main = CASE.sub(case_entry, main)

    # TestMain's child-process hooks name their test classes directly. A subset leaves out the hooks of the
    # classes it does not run, so only the selected classes are compiled, as with a full run of those classes.
    def child_hook(match):
        return match[0] if match[1] in selected else ""

    main = CHILD_HOOK.sub(child_hook, main)
    main = add_before(main, "\tpublic function new()", "\t#if eval\n\tstatic function main():Void new TestMain();\n\t#end\n\n")
    main = add_before(main, "\t\tvar runner = new Runner();", """\t\t#if harness_lime_unit_reference
\t\tharness.CaptureProvenance.requireLimeReference("8.4.0");
\t\t#end
\n""")
    main = add_before(main, "\t\tReport.create(runner);", "\t\tLimeUnitReport.attach(runner);\n")
    if flight_cases:
        main = add_before(main, "\t\tLimeUnitReport.attach(runner);", "".join(
            f"\t\tif (!TestChild.isChild()) runner.addCase(new {case}());\n" for case in flight_cases))
    shutil.copytree(UPSTREAM, args.project, dirs_exist_ok=True)
    (args.project / "src/TestMain.hx").write_text(main, encoding="utf-8")
    if not args.reference:
        strip_not_applicable(args.project, selected)
    shutil.copyfile(HERE / "LimeUnitReport.hx", args.project / "src/LimeUnitReport.hx")
    for case in flight_cases:
        target = args.project / "src" / FLIGHT_CASE_CLASSES[case].relative_to(FLIGHT_CASES)
        if target.exists():
            raise SystemExit(f"The flight case {case} has the name of one of Lime's test classes.")
        shutil.copyfile(FLIGHT_CASE_CLASSES[case], target)
    manifest = args.project / "project.xml"
    xml = manifest.read_text(encoding="utf-8")
    xml = xml.replace('<app file="TestMain" main="TestMain" />', '<app file="TestMain" main="TestMain" path="bin" />', 1)
    harness = escape((HERE.parent / "src").as_posix(), quote=True)
    if args.reference:
        xml = add_before(xml, "\t<source path=\"src\" />", f'\t<source path="{harness}" />\n\t<haxedef name="harness_lime_unit_reference" />\n')
    else:
        # Lime's native builds define lime_sdl_sound and lime_openal, and the suite's audio cases are compiled only
        # under them. lime-flight's library never reads either define, so the candidate test build sets both
        # (test build only) to compile those cases against lime-flight's audio.
        xml = add_before(xml, "\t<source path=\"src\" />", '\t<haxedef name="lime" value="8.4.0" />\n'
            + ('\t<haxedef name="lime_sdl_sound" />\n\t<haxedef name="lime_openal" />\n' if args.native_audio else ""))
    manifest.write_text(xml, encoding="utf-8")
    print(f"Prepared {len(selected)} classes and {sum(len(cases[cls]) for cls in selected)} distinct test declarations in {args.project}"
          + (f", and lime-flight's own {', '.join(flight_cases)}" if flight_cases else ""))


def strip_not_applicable(project, selected):
    """Removes each not-applicable case from the candidate project, with the metadata and balanced conditional lines
    above it, as the OpenFL suite does. A listed case that no longer exists stops."""
    for case in sorted(NOT_APPLICABLE):
        owner, method = case.rsplit(".", 1)
        path = project / "src" / (owner.replace(".", "/") + ".hx")
        # Every copied class is stripped, not only the selected ones: a selected class may call into another's helpers,
        # which compiles that class too. An entry naming a whole class has no method to strip.
        if case in NOT_APPLICABLE_CLASSES or not path.exists():
            continue
        text = path.read_text(encoding="utf-8")
        span = SUITE.method_span(text, method)
        if span is None:
            raise SystemExit(f"Stale not-applicable entry: {case} no longer exists in {path.relative_to(project)}")
        main = (project / "src/TestMain.hx").read_text(encoding="utf-8")
        if not method.startswith(("test", "spec")):
            # A listed helper is one a child copy of the application runs: its TestMain hook goes with it
            main = CHILD_HOOK.sub(lambda match: "" if f"{owner}.{method}(" in match[0] else match[0], main)
            (project / "src/TestMain.hx").write_text(main, encoding="utf-8")
        path.write_text(unused_helpers(unused_internals(text[:span[0]] + text[span[1]:].lstrip("\n")), main), encoding="utf-8")


HELPER = re.compile(r"(?m)^\t(?:(?:public|private|static|inline|override)\s+)*function (\w+)\s*[<(]")
LIFECYCLE = {"new", "setup", "teardown", "setupClass", "teardownClass"}


def unused_helpers(text, main=""):
    """Drops a helper method (not a case or a utest lifecycle method) that nothing left in the file or TestMain
    calls, so a helper only the removed cases used, which may reach Lime's own backend, is not compiled."""
    while True:
        for match in HELPER.finditer(text):
            name = match[1]
            # A property's accessor is called through the property, never by its name
            if name.startswith(("test", "get_", "set_")) or name in LIFECYCLE:
                continue
            span = SUITE.method_span(text, name)
            if span is None:
                continue
            rest = text[:span[0]] + text[span[1]:]
            if not re.search(r"\b" + re.escape(name) + r"\b", rest + main):
                text = rest
                break
        else:
            return text


INTERNAL_REFERENCE = re.compile(r"(?m)^(?:import (lime\._internal\.[\w.]+);|@:access\((lime\._internal\.[\w.]+)\))[ \t]*\n")


def unused_internals(text):
    """Drops an import of, or class-level access to, one of Lime's internal classes once no case left in the file
    names it, so a class whose only use of stock's backend was in a not-applicable case still compiles."""
    def keep(match):
        name = (match[1] or match[2]).rpartition(".")[2]
        rest = INTERNAL_REFERENCE.sub("", text)
        return match[0] if re.search(r"\b" + re.escape(name) + r"\b", rest) else ""
    return INTERNAL_REFERENCE.sub(keep, text)


def compare(args):
    stock = {name: row for name, row in records(args.stock_log).items()
             if re.search(args.classes, name.rpartition(".")[0]) and name not in EXTERNAL}
    flight = records(args.flight_log) if args.flight_log else {}
    counts = defaultdict(Counter)
    failures = []
    not_run = []
    for name, row in stock.items():
        count = counts[name.rpartition(".")[0]]
        if row["state"] == "pass" and name in args.not_run:
            # Left out of a rerun after the known fault: not run, so neither a pass nor a failure
            not_run.append(name)
        elif row["state"] == "pass" and (name in NOT_APPLICABLE or name.rpartition(".")[0] in NOT_APPLICABLE_CLASSES):
            count["n/a"] += 1
        elif row["state"] == "pass":
            count["gate"] += 1
            outcome = flight.get(name)
            if outcome and outcome["state"] == "pass":
                count["matched"] += 1
            elif args.flight_log:
                failures.append(name + " — " + ("; ".join(outcome["detail"]) if outcome else "no candidate result"))
        else:
            count[row["state"]] += 1
    own = []
    # lime-flight's own cases have no stock result: every one of a selected class's cases must pass
    for case in sorted(case for case in FLIGHT_CASE_CLASSES if re.search(args.classes, case)):
        if not args.flight_log:
            continue
        rows = {name: row for name, row in flight.items() if name.rpartition(".")[0] == case}
        passed = sum(row["state"] == "pass" for row in rows.values())
        own.append(f"| `{case}` (lime-flight's own) | {passed}/{len(rows)} | — | — | — |")
        if not rows:
            failures.append(case + " — no candidate result")
        failures.extend(f"{name} — " + "; ".join(row["detail"]) for name, row in sorted(rows.items()) if row["state"] != "pass")
        counts.setdefault(case, Counter())["gate"] += len(rows)
    print("| Test class | Flight pass / stock pass | Not applicable | Stock fail | Stock skip |")
    print("| --- | ---: | ---: | ---: | ---: |")
    for name, count in sorted(counts.items()):
        if name in FLIGHT_CASE_CLASSES:
            continue
        matched = count["matched"] if args.flight_log else "—"
        print(f'| `{name}` | {matched}/{count["gate"]} | {count["n/a"]} | {count["fail"]} | {count["skip"]} |')
    for line in own:
        print(line)
    for name in sorted(name for name in stock if name in NOT_APPLICABLE and stock[name]["state"] == "pass"):
        print(f"- Not applicable `{name}` — {NOT_APPLICABLE[name]}")
    for name, row in stock.items():
        if row["state"] != "pass":
            print(f'- Stock {row["state"]} `{name}` — {"; ".join(row["detail"])}')
    for name in not_run:
        print(f"- Not run `{name}` — KNOWN hxcpp 4.3.2 fault (agents/lime-upstream.md), suite rerun without it")
    for name in failures:
        print(f"- Flight {name}")
    if not counts or not sum(count["gate"] for count in counts.values()):
        raise SystemExit("No stock-passing tests match the requested classes.")
    if failures:
        raise SystemExit(1)


def record(args):
    # The stock results the gate compares against, one LIME_UNIT row per case with the environment's skips already
    # folded in, so the committed file is the stock behaviour and nothing else (regenerated only on a re-pin)
    rows = records(args.stock_log)
    lines = [PREFIX + json.dumps(row, sort_keys=True) for _, row in sorted(rows.items())]
    lines.append(PREFIX + json.dumps({"complete": True}))
    args.output.write_text("\n".join(lines) + "\n", encoding="utf-8")
    states = Counter(row["state"] for row in rows.values())
    print(f"Recorded {len(rows)} stock results in {args.output}: " + ", ".join(f"{n} {state}" for state, n in sorted(states.items())))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(required=True)
    setup = commands.add_parser("prepare")
    setup.add_argument("project", type=Path)
    setup.add_argument("--reference", action="store_true")
    setup.add_argument("--classes", default=".", help="regular expression over registered test classes")
    setup.add_argument("--exclude", action="append", default=[], help="one named case omitted during recovery from a recorded crash")
    setup.add_argument("--stock-log", type=Path, help="register stock-passing test IDs only")
    setup.add_argument("--no-native-audio", dest="native_audio", action="store_false",
                       help="leave lime_sdl_sound and lime_openal undefined, as a browser candidate needs (stock's HTML5 build defines neither)")
    setup.add_argument("--native-audio", dest="native_audio", action="store_true", help=argparse.SUPPRESS)
    setup.set_defaults(native_audio=True)
    setup.set_defaults(action=prepare)
    gate = commands.add_parser("compare")
    gate.add_argument("stock_log", type=Path)
    gate.add_argument("flight_log", type=Path, nargs="?")
    gate.add_argument("--classes", default=".", help="regular expression over tested classes")
    gate.add_argument("--not-run", action="append", default=[], help="a stock-passing case the run left out, reported as not run")
    gate.set_defaults(action=compare)
    keep = commands.add_parser("record", help="write a stock log's results in the form committed for the gate")
    keep.add_argument("stock_log", type=Path)
    keep.add_argument("output", type=Path)
    keep.set_defaults(action=record)
    args = parser.parse_args()
    args.action(args)


if __name__ == "__main__":
    main()
