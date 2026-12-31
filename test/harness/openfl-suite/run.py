#!/usr/bin/env python3
"""Run pinned OpenFL test projects and compare cases against paired stock output."""

import argparse
import hashlib
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import json
import os
import re
from pathlib import Path
import shutil
import signal
import subprocess
import tarfile
from tempfile import TemporaryDirectory
from threading import Thread
from xml.etree import ElementTree as XML
from zipfile import ZipFile


HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
PINS = json.loads((HERE.parent / "vendored-sources.json").read_text())
EDITIONS = {"9.5.3": "openfl-9.5.3", "9.6.0-dev": "openfl-9.6.0-dev-ca023f9"}
ROUTES = ("stock-hl", "stock-cpp", "stock-chromium", "flight-sdl-hl", "flight-sdl-cpp",
          "flight-winit-hl", "flight-winit-cpp", "flight-chromium", "flight-npm-esm", "flight-lime-chromium")
MARKER = "OPENFL_SUITE_RESULT "


def arguments():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("edition", choices=EDITIONS)
    parser.add_argument("route", choices=ROUTES)
    parser.add_argument("output", type=Path)
    parser.add_argument("projects", nargs="+")
    parser.add_argument("--lime84", type=Path, required=True, help="stock Lime 8.4.0 release zip")
    parser.add_argument("--openfl-archive", type=Path, help="pinned stock OpenFL source archive")
    parser.add_argument("--utest-archive", type=Path, required=True, help="pinned utest 1.13.2 zip")
    parser.add_argument("--library", action="append", default=[], metavar="NAME=PATH",
                        help="local Haxelib dependency root, repeat for hxcpp, hxp, format and target dependencies")
    parser.add_argument("--flight-hx", type=Path, default=os.environ.get("FLIGHT_HX_ROOT"),
                        help="the pinned flight-hx clone registered as flight, as a user registers it; lime-flight's "
                             "tools build Flight's desktop binary from it (default FLIGHT_HX_ROOT)")
    parser.add_argument("--npm-reference", type=Path, help="pinned OpenFL 9.5.2 npm archive for Haxe externs")
    parser.add_argument("--npm-package", type=Path, help="built OpenFL npm package containing lib-esm")
    parser.add_argument("--stock-results", type=Path, help="paired stock results.json")
    parser.add_argument("--chromium", default=os.environ.get("CHROMIUM", "chromium"))
    parser.add_argument("--build-timeout", type=int, default=900)
    parser.add_argument("--run-timeout", type=int, default=120)
    return parser.parse_args()


def archive_check(path, expected):
    if path is None:
        raise ValueError("The selected route requires a pinned archive")
    with path.open("rb") as source:
        actual = hashlib.file_digest(source, "sha256").hexdigest()
    if actual != expected:
        raise ValueError(f"Unexpected archive hash for {path}: {actual}")


def extract_zip(archive, destination):
    with ZipFile(archive) as source:
        source.extractall(destination)
    manifests = sorted(destination.rglob("haxelib.json"), key=lambda path: len(path.parts))
    return manifests[0].parent


def register(registry, name, library):
    library = library.resolve()
    manifest = json.loads((library / "haxelib.json").read_text())
    if name == "hxcpp" and manifest["name"] == "libhxcpp":
        # As `haxelib run libhxcpp setup` leaves it: libhxcpp itself, and hxcpp pointed at it
        register(registry, "libhxcpp", library)
    elif manifest["name"] != name:
        raise ValueError(f"Expected {name} at {library}, got {manifest['name']}")
    directory = registry / name
    directory.mkdir()
    (directory / ".dev").write_text(str(library) + "\n")


def prepare(options, work):
    stock = options.route.startswith("stock-")
    npm = options.route == "flight-npm-esm"
    root = work / "openfl"
    root.mkdir()
    archive_check(options.lime84, PINS["OpenFL suite Lime 8.4 release"]["sha256"])
    lime84 = extract_zip(options.lime84, work / "lime84")
    lime = lime84 if stock else REPO / "lime"
    # flight-lime-chromium is stock OpenFL from the pinned archive over lime-flight and the Flight web package.
    if stock or options.route == "flight-lime-chromium":
        archive_check(options.openfl_archive, PINS[EDITIONS[options.edition]]["sha256"])
        with tarfile.open(options.openfl_archive) as source:
            # GitHub's source archives hold one top folder (openfl-9.5.3/); the library is what is inside it
            top = {entry.name.split("/")[0] for entry in source}
            prefix = top.pop() + "/" if len(top) == 1 else ""
            members = []
            for entry in source:
                name = entry.name.removeprefix(prefix)
                if not name or name == entry.name and prefix or name.split("/")[0] == "tests":
                    continue
                entry.name = name
                members.append(entry)
            source.extractall(root, members=members, filter="data")
    elif npm:
        archive_check(options.npm_reference, PINS["OpenFL suite npm reference"]["sha256"])
        if not options.npm_package or not options.flight_hx:
            raise ValueError("Pass --npm-package and --flight-hx for Flight npm ESM")
    else:
        library = REPO / "openfl"
        manifest = json.loads((library / "haxelib.json").read_text())
        manifest.update(name="openfl", version="9.5.3")
        (root / "haxelib.json").write_text(json.dumps(manifest))
        for source in library.iterdir():
            if source.name != "haxelib.json":
                (root / source.name).symlink_to(source, target_is_directory=source.is_dir())
    tests = HERE / "vendor" / EDITIONS[options.edition] / "tests"
    work_tests = root / "tests"
    work_tests.mkdir()
    for entry in tests.iterdir():
        if entry.is_file():
            shutil.copy2(entry, work_tests / entry.name)
    for name in options.projects:
        project = tests / name
        if Path(name).name != name or name in (".", "..") or not (project / "project.xml").is_file():
            raise ValueError(f"Unknown project for {options.edition}: {name}")
        shutil.copytree(project, work_tests / name)
    archive_check(options.utest_archive, PINS["OpenFL suite utest"]["sha256"])
    utest = extract_zip(options.utest_archive, work / "utest")
    registry = work / "haxelib"
    registry.mkdir()
    libraries = [("utest", utest)]
    if not npm:
        libraries.extend((("openfl", root), ("lime", lime)))
    for name, library in libraries:
        register(registry, name, library)
    for spec in options.library:
        name, path = spec.split("=", 1)
        library = Path(path)
        if library.suffix == ".zip":
            pin = PINS["OpenFL suite Lime 8.4 dependencies"].get(name) or PINS[name]
            archive_check(library, pin["sha256"])
            library = extract_zip(library, work / name)
        if name in ("hxp", "format"):
            metadata = json.loads((library / "haxelib.json").read_text())
            if metadata["version"] != PINS[name]["version"]:
                raise ValueError(f"Expected {name} {PINS[name]['version']} at {library}")
        register(registry, name, library)
    env = os.environ.copy()
    env.update(HAXELIB_PATH=str(registry),
               SDL_AUDIODRIVER="dummy", SDL_AUDIO_DRIVER="dummy", SDL_VIDEODRIVER="x11", SDL_VIDEO_DRIVER="x11")
    if stock and options.route.endswith("-hl"):
        # Stock runs on the HashLink Lime ships. lime-flight's HashLink export carries its own runtime (libhl and the
        # launcher beside the application), as any lime-flight application does, so a Flight route adds none.
        runtime = lime84 / "templates/bin/hl/Linux64"
        for name in ("PATH", "LD_LIBRARY_PATH"):
            env[name] = os.pathsep.join([str(runtime), *filter(None, [env.get(name)])])
    if not stock and not npm:
        # The three registrations a user makes: openfl and lime from this clone, flight the pinned flight-hx clone.
        # lime-flight's tools build their own Flight binary from it, as for any application (no separate SDK).
        if options.flight_hx is None:
            raise ValueError("Pass --flight-hx (or set FLIGHT_HX_ROOT) for Flight routes")
        flight_hx = Path(options.flight_hx).resolve()
        register(registry, "flight", flight_hx)
        env["FLIGHT_HX_ROOT"] = str(flight_hx)
    if npm and not (options.npm_package / "lib/openfl/Lib.hx").is_file():
        raise ValueError("The npm package has no Haxe externs; rebuild it with scripts/npm/build.mjs")
    # The npm route compiles against the Haxe externs the built package ships, derived from the checked archive.
    roots = (options.npm_package.resolve() / "lib", utest / "src") if npm else (root / "src", lime / "src", utest / "src")
    return root, roots, env


def wrapper(project, roots, winit):
    upstream = XML.parse(project / "project.xml").getroot()
    app = upstream.find("app")
    filename = (app.get("file") if app is not None else None) or "MyApplication"
    gate = XML.Element("project")
    XML.SubElement(gate, "include", path="project.xml")
    XML.SubElement(gate, "source", path=str(HERE / "src"))
    XML.SubElement(gate, "app", path="suite-export", file=filename)
    XML.SubElement(gate, "haxeflag", name="--macro",
                   value="opensuite.SuiteMacro.configure(" + ",".join(json.dumps(str(root)) for root in roots) + ")")
    if winit:
        XML.SubElement(gate, "define", name="openfl_flight_winit")
    XML.ElementTree(gate).write(project / "suite-gate.xml", encoding="utf-8")
    return filename


def run(command, cwd, env, log, timeout):
    with log.open("w") as output, subprocess.Popen(command, cwd=cwd, env=env, stdout=output,
                                                   stderr=subprocess.STDOUT, start_new_session=True) as child:
        try:
            return child.wait(timeout=timeout)
        except subprocess.TimeoutExpired:
            os.killpg(child.pid, signal.SIGKILL)
            child.wait()
            return 124


def run_browser(options, binary, env, log):
    module = partial(SimpleHTTPRequestHandler, directory=binary)
    with ThreadingHTTPServer(("127.0.0.1", 0), module) as server:
        thread = Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            command = ["node", str(HERE / "run-chromium.mjs"), options.chromium,
                       f"http://127.0.0.1:{server.server_port}/index.html", str(options.run_timeout)]
            return run(command, binary, env, log, options.run_timeout + 15)
        finally:
            server.shutdown()


def build_npm_project(options, project, roots, env, directory):
    config = XML.parse(project / "project.xml").getroot()
    binary = project / "suite-export"
    binary.mkdir()
    source = binary / "consumer.js"
    macro = "opensuite.SuiteMacro.configureCases(" + ",".join(json.dumps(str(root)) for root in roots) + ")"
    command = ["haxe", "-cp", ".", "-cp", str(HERE / "src"), "--main", config.find("app").get("main", "Main"),
               "-D", "html5", "-D", "openfljs", "-D", "openfl=9.5.2", "--macro", macro, "-js", str(source)]
    for entry in config.findall("source"):
        command.extend(("-cp", entry.attrib["path"]))
    for entry in config.findall("define"):
        command.extend(("-D", entry.attrib["name"]))
    for name in (entry.attrib["name"] for entry in config.findall("haxelib")):
        if name != "openfl":
            command.extend(("-lib", name))
    command.extend(("-cp", str(roots[0])))
    status = run(command, project, env, directory / "build.log", options.build_timeout)
    if status:
        return status, binary
    startup = binary / "startup.mjs"
    startup.write_text('import Application from "openfl/display/Application";\n'
                       'new Application().createWindow({ width: innerWidth, height: innerHeight, frameRate: 60 });\n'
                       'await import("./consumer.js");\n')
    command = ["node", str(HERE / "bundle-npm.mjs"), str(options.flight_hx.resolve()),
               str(options.npm_package.resolve()), str(startup)]
    status = run(command, project, env, directory / "bundle.log", options.build_timeout)
    if not status:
        for entry in config.findall("assets"):
            source_path = entry.attrib["path"]
            destination = binary / entry.get("rename", source_path)
            exclude = entry.get("exclude", "").split()
            shutil.copytree(project / source_path, destination, dirs_exist_ok=True,
                            ignore=shutil.ignore_patterns(*exclude))
        (binary / "index.html").write_text('<!doctype html><meta charset="utf-8"><title>OpenFL suite</title>'
                                          '<style>html,body{margin:0;height:100%;overflow:hidden}</style>'
                                          '<body><script type="module" src="./app.mjs"></script></body>\n')
    return status, binary


def run_project(options, project, roots, env, output):
    npm = options.route == "flight-npm-esm"
    runtime = options.route.split("-")[-1]
    directory = output / project.name
    directory.mkdir()
    env = {**env, "XDG_DATA_HOME": str(project / "suite-data")}
    if npm:
        build_exit, binary = build_npm_project(options, project, roots, env, directory)
    else:
        target = {"hl": "hl", "cpp": "linux", "chromium": "html5"}[runtime]
        filename = wrapper(project, roots, "winit" in options.route)
        build = ["haxelib", "run", "lime", "build", "suite-gate.xml", target, "-debug", "-nocolor"]
        if runtime == "cpp" and env.get("HXCPP_COMPILE_CACHE"):
            cache = Path(env["HXCPP_COMPILE_CACHE"]).resolve()
            cache.mkdir(parents=True, exist_ok=True)
            build = ["flock", "--exclusive", str(cache / ".openfl-haxeflixel-build.lock"), *build]
        build_exit = run(build, project, env, directory / "build.log", options.build_timeout)
        binary = project / "suite-export" / target / "bin"
    result = {"buildExit": build_exit, "cases": []}
    if build_exit:
        return result
    log = directory / "runtime.log"
    if npm or runtime == "chromium":
        result["runtimeExit"] = run_browser(options, binary, env, log)
    else:
        executable = binary / filename
        command = [str(executable)] if executable.exists() else ["hl", str(binary / "hlboot.dat")]
        result["runtimeExit"] = run(["xvfb-run", "-a", *command], binary, env, log, options.run_timeout)
    reports = [json.loads(line[len(MARKER):]) for line in log.read_text(errors="replace").splitlines() if line.startswith(MARKER)]
    result["reported"] = bool(reports)
    if len(reports) > 1:
        result["reportError"] = f"Expected one case report, got {len(reports)}"
        return result
    result["cases"] = reports[0] if reports else []
    if len({case["id"] for case in result["cases"]}) != len(result["cases"]):
        result["reportError"] = "Duplicate case identity"
    return result


def internal_tests(edition, route):
    """Test methods that reach OpenFL's private implementation (`internal-tests.json`). Flight routes
    remove them from their temporary project copy and report them as not applicable. A test entry names
    the private `member` it reads, or `via`, the shared helper it calls; a `shared` entry names a helper,
    setup or teardown method and the member it reads. A test entry may add `import`, a type it imports
    that is removed once the remaining file no longer names it. A `requires-define` entry names a whole
    test class compiled only under a define, such as Lime's `lime_cairo`: nothing is removed, and its
    cases are not applicable only on a route whose build does not set that define.
    An entry with `routes` applies only on those routes: the npm ESM route compiles against the
    package's Haxe externs, which omit private members that the routes compiling openfl-flight's source
    still reach. Two kinds must be scoped with `routes`: a `class` entry removes a whole test class that
    names a missing type (`member`, such as an `_internal` import) at file level, with its `addCase`
    registration; a `project` entry (case "*") skips a whole project and reports its stock cases not
    applicable."""
    if route.startswith("stock-"):
        return {}
    relevant = {}
    for entry in json.loads((HERE / "internal-tests.json").read_text()):
        if entry.get("kind") == "requires-define":
            incomplete = not all(entry.get(field) for field in ("edition", "project", "file", "case", "reason", "define")) \
                or entry.get("member") or entry.get("via") or "." in entry["case"]
        elif entry.get("kind") == "project":
            incomplete = not all(entry.get(field) for field in ("edition", "project", "case", "reason", "routes")) \
                or entry["case"] != "*" or entry.get("file") or entry.get("member") or entry.get("via")
        elif entry.get("kind") == "class":
            incomplete = not all(entry.get(field) for field in ("edition", "project", "file", "case", "reason", "member", "routes")) \
                or entry.get("via") or "." in entry["case"]
        else:
            incomplete = not all(entry.get(field) for field in ("edition", "project", "file", "case", "reason")) \
                or bool(entry.get("member")) == bool(entry.get("via")) or (entry.get("kind") == "shared" and not entry.get("member"))
        if incomplete:
            raise ValueError(f"Incomplete internal test entry for {entry.get('case')}")
        if "routes" in entry and (not isinstance(entry["routes"], list) or not entry["routes"]):
            raise ValueError(f"Internal test entry for {entry.get('case')} needs a non-empty routes list")
        if entry["edition"] != edition or route not in entry.get("routes", [route]):
            continue
        key = (entry["project"], entry["case"])
        if key in relevant:
            raise ValueError(f"Duplicate internal test entry for {key}")
        relevant[key] = entry
    return relevant


def method_span(text, method):
    """The start of the line declaring `method` and the end of its body, or None."""
    found = re.search(r"\bfunction\s+" + re.escape(method) + r"\s*\(", text)
    if not found:
        return None
    index = text.index("{", found.end())
    depth = 0
    while True:
        depth += {"{": 1, "}": -1}.get(text[index], 0)
        index += 1
        if depth == 0:
            return method_prefix_start(text, text.rfind("\n", 0, found.start()) + 1), index


def method_prefix_start(text, start):
    """Moves `start` back over the metadata and conditional lines directly above a method, such as
    `#if !lime` / `@Ignored` / `#end`, so removing the method does not leave them on the next one. Only a
    balanced run of conditionals is taken; an `#if` that also encloses the method is left in place."""
    lines = text[:start].split("\n")[:-1]
    taken = []
    while lines and re.match(r"\s*(@|#if\b|#elseif\b|#else\b|#end\b)", lines[-1]):
        taken.insert(0, lines.pop())
    while taken:
        depth = 0
        for line in taken:
            if re.match(r"\s*#if\b", line):
                depth += 1
            elif re.match(r"\s*#end\b", line):
                depth -= 1
                if depth < 0:
                    break
        if depth == 0:
            break
        taken.pop(0)
    return start - sum(len(line) + 1 for line in taken)


def strip_internal_tests(project, name, internals):
    """Removes each listed method from the copied project. A listed method that no longer exists, or no
    longer references the member or helper it is listed for, stops the run so the list cannot go stale.
    A shared method is removed only when every test in its class that depends on it is listed too."""
    entries = [(case, entry) for (entry_project, case), entry in internals.items() if entry_project == name
               and entry.get("kind") != "project"]
    for case, entry in entries:
        if entry.get("kind") == "requires-define":
            check_requires_define(project, case, entry)
    for case, entry in entries:
        if entry.get("kind") == "class":
            strip_internal_class(project, case, entry)
    entries = [(case, entry) for case, entry in entries if entry.get("kind") not in ("requires-define", "class")]
    for case, entry in sorted(entries, key=lambda item: item[1].get("kind") == "shared"):
        path = project / entry["file"]
        text = path.read_text()
        owner, method = case.rsplit(".", 1)
        if path.stem != owner:
            raise ValueError(f"Internal test {case} is not in {entry['file']}")
        span = method_span(text, method)
        if span is None:
            raise ValueError(f"Stale internal test entry: {case} no longer exists in {entry['file']}")
        body = text[span[0]:span[1]]
        reference = r"\." + re.escape(entry["member"]) + r"\b" if entry.get("member") else r"\b" + re.escape(entry["via"]) + r"\s*\("
        if not re.search(reference, body):
            raise ValueError(f"Stale internal test entry: {case} no longer references {entry.get('member') or entry['via']}")
        if entry.get("kind") == "shared":
            fixture = method in ("setup", "teardown", "setupClass", "teardownClass")
            for test in re.findall(r"\bfunction\s+(test\w*)\s*\(", text):
                test_span = method_span(text, test)
                if (fixture or re.search(r"\b" + re.escape(method) + r"\s*\(", text[test_span[0]:test_span[1]])) \
                        and (name, f"{owner}.{test}") not in internals:
                    raise ValueError(f"Shared internal {case} is used by {owner}.{test}, which is not listed")
        path.write_text(text[:span[0]] + text[span[1]:])
    for case, entry in sorted(entries, key=lambda item: item[0]):
        if not entry.get("import"):
            continue
        path = project / entry["file"]
        text = path.read_text()
        line = re.compile(r"^[ \t]*import\s+" + re.escape(entry["import"]) + r"\s*;[ \t]*\n", re.M)
        if not line.search(text):
            if any(other.get("import") == entry["import"] and other["file"] == entry["file"] for _, other in entries if other is not entry):
                continue
            raise ValueError(f"Stale internal test entry: {entry['file']} no longer imports {entry['import']}")
        text = line.sub("", text, count=1)
        if re.search(r"\b" + re.escape(entry["import"].rsplit(".", 1)[-1]) + r"\b", text):
            raise ValueError(f"{entry['import']} is still used in {entry['file']} by a test that is not listed")
        path.write_text(text)


def strip_internal_class(project, owner, entry):
    """Deletes a whole test class and the one `addCase` line that registers it."""
    path = project / entry["file"]
    if path.stem != owner or not path.is_file():
        raise ValueError(f"Stale internal test entry: class {owner} no longer exists in {entry['file']}")
    if not re.search(r"\b" + re.escape(entry["member"]) + r"\b", path.read_text()):
        raise ValueError(f"Stale internal test entry: class {owner} no longer references {entry['member']}")
    registration = re.compile(r"^[ \t]*runner\.addCase\(\s*new\s+" + re.escape(owner) + r"\s*\(\s*\)\s*\);[ \t]*\n", re.M)
    found = [(source, match) for source in sorted(project.rglob("*.hx")) if source != path
             for match in registration.finditer(source.read_text())]
    if len(found) != 1:
        raise ValueError(f"Internal test class {owner} needs exactly one addCase registration, found {len(found)}")
    source, match = found[0]
    text = source.read_text()
    source.write_text(text[:match.start()] + text[match.end():])
    path.unlink()


def check_requires_define(project, owner, entry):
    """The class must still be declared, and only inside an #if that requires the define."""
    path = project / entry["file"]
    text = path.read_text()
    if path.stem != owner:
        raise ValueError(f"Internal test {owner} is not in {entry['file']}")
    declared = re.search(r"^\s*(?:@:\w+(?:\([^)]*\))?\s*)*class\s+" + re.escape(owner) + r"\b", text, re.M)
    if not declared:
        raise ValueError(f"Stale internal test entry: class {owner} no longer exists in {entry['file']}")
    stack = []
    for line in text[:declared.start()].splitlines():
        line = line.strip()
        if line.startswith("#if"):
            stack.append(line[3:])
        elif line.startswith("#elseif") or line.startswith("#else"):
            if stack:
                stack[-1] = None
        elif line.startswith("#end") and stack:
            stack.pop()
    required = re.compile(r"(?<![!\w])" + re.escape(entry["define"]) + r"\b")
    if not any(condition and required.search(condition) and "||" not in condition for condition in stack):
        raise ValueError(f"Stale internal test entry: class {owner} is no longer compiled only with {entry['define']}")


def build_defines(project):
    """The defines the generated build files pass, read from the project's hxml files."""
    defines = set()
    for hxml in project.glob("suite-export/*/haxe/*.hxml"):
        defines.update(re.findall(r"^\s*-D\s+([\w.-]+)", hxml.read_text(errors="replace"), re.M))
        defines.update(re.findall(r"^\s*--define\s+([\w.-]+)", hxml.read_text(errors="replace"), re.M))
    return {define.split("=")[0] for define in defines}


def flash_divergences(edition, route):
    entries = json.loads((HERE / "flash-divergences.json").read_text())
    relevant = {}
    for entry in entries:
        if not all(entry[field] for field in ("reference", "reason", "proposal", "details")):
            raise ValueError(f"Incomplete Flash divergence for {entry['case']}")
        if entry["edition"] == edition and route in entry["routes"]:
            key = (entry["project"], entry["case"])
            if key in relevant:
                raise ValueError(f"Duplicate Flash divergence for {key}")
            relevant[key] = entry
    return relevant


def compared(stock, candidate, project, divergences, internals, defines=frozenset()):
    baseline = {case["id"] for case in stock["cases"] if case["status"] == "pass"}
    observed = {case["id"]: case for case in candidate["cases"]}
    stock_ids = {case["id"] for case in stock["cases"]}
    if candidate.get("reportError"):
        observed.clear()
    expected = {}
    failures = {}
    passed = 0
    excluded = {}
    for case in sorted(baseline):
        if (project, "*") in internals:
            excluded[case] = {"status": "not-applicable", "reason": internals[(project, "*")]["reason"]}
            continue
        if (project, case) in internals:
            entry = internals[(project, case)]
            excluded[case] = {"status": "not-applicable", "reason": entry["reason"], "member": entry.get("member") or entry["via"]}
            continue
        owner = internals.get((project, case.rsplit(".", 1)[0]))
        if owner and owner.get("kind") == "class":
            excluded[case] = {"status": "not-applicable", "reason": owner["reason"], "member": owner["member"]}
            continue
        if owner and owner.get("kind") == "requires-define" and owner["define"] not in defines:
            excluded[case] = {"status": "not-applicable", "reason": owner["reason"], "define": owner["define"]}
            continue
        actual = observed.get(case, {})
        status = actual.get("status", "missing")
        if status == "pass":
            passed += 1
        else:
            entry = divergences.get((project, case))
            if status == "fail" and entry and sorted(actual["details"]) == sorted(entry["details"]):
                expected[case] = {"status": "expected-divergent", "reason": entry["reason"],
                                  "reference": entry["reference"], "proposal": entry["proposal"]}
            else:
                failures[case] = status
    return {"passed": passed, "total": len(baseline) - len(expected) - len(excluded), "failures": failures,
            "expectedDivergent": expected, "notApplicable": excluded, "targetOnly": sorted(observed.keys() - stock_ids)}


def main():
    options = arguments()
    output = options.output.resolve()
    output.mkdir(parents=True)
    paired = json.loads(options.stock_results.read_text()) if options.stock_results else None
    if paired:
        expected_route = "stock-chromium" if options.route == "flight-npm-esm" else "stock-" + options.route.split("-")[-1]
        if options.route.startswith("stock-") or paired["edition"] != options.edition or paired["route"] != expected_route:
            raise ValueError("Comparison requires the stock run for the same edition and runtime")
    summary = {"edition": options.edition, "route": options.route, "projects": {}}
    divergences = flash_divergences(options.edition, options.route) if paired else {}
    internals = internal_tests(options.edition, options.route)
    failed = False
    with TemporaryDirectory(prefix="openfl-suite-") as scratch:
        root, roots, env = prepare(options, Path(scratch))
        for name in options.projects:
            if (name, "*") in internals:
                # The whole project does not apply on this route; it is not built.
                result = {"buildExit": 0, "runtimeExit": 0, "reported": True, "cases": [], "notRun": internals[(name, "*")]["reason"]}
            else:
                strip_internal_tests(root / "tests" / name, name, internals)
                result = run_project(options, root / "tests" / name, roots, env, output)
            stock_usable = True
            if paired:
                stock = paired["projects"][name]
                stock_usable = stock.get("reported") and not stock.get("reportError")
                if options.route == "flight-npm-esm" and result["buildExit"]:
                    result["comparisonUnavailable"] = "Project did not build against the npm ESM package"
                elif stock.get("reported") and not stock.get("reportError"):
                    result["comparison"] = compared(stock, result, name, divergences, internals,
                                                    build_defines(root / "tests" / name))
                    failed |= bool(result["comparison"]["failures"])
                else:
                    # Stock passes nothing here to hold Flight to (it does not build or
                    # report on this route), so the project is shown but does not gate.
                    result["comparisonUnavailable"] = "Stock produced no usable utest report"
            if stock_usable:
                failed |= bool(result["buildExit"] or result.get("reportError"))
                if not result.get("reported"):
                    failed |= bool(result.get("runtimeExit"))
            summary["projects"][name] = result
            (output / "results.json").write_text(json.dumps(summary, indent=2) + "\n")
            passed = sum(case["status"] == "pass" for case in result["cases"])
            comparison = result.get("comparison")
            score = f"paired {comparison['passed']}/{comparison['total']}" if comparison else f"observed {passed}/{len(result['cases'])}"
            if comparison and comparison["expectedDivergent"]:
                score += f" with {len(comparison['expectedDivergent'])} expected-divergent"
            if comparison and comparison["notApplicable"]:
                reasons = {}
                for entry in comparison["notApplicable"].values():
                    reasons[entry["reason"]] = reasons.get(entry["reason"], 0) + 1
                score += "".join(f" and {count} not applicable ({'OpenFL internals' if reason == 'tests OpenFL internals' else reason})"
                                 for reason, count in reasons.items())
            if result.get("comparisonUnavailable"):
                score = result["comparisonUnavailable"]
            print(f"{options.edition} {options.route} {name} {score} (build {result['buildExit']}, run {result.get('runtimeExit', '-')})", flush=True)
    return int(failed)


if __name__ == "__main__":
    raise SystemExit(main())
