import json
from pathlib import Path

root = Path(__file__).resolve().parent
expected = {
    Path(row["demo"]).name
    for row in json.loads((root / "product/test/display-smoke/haxeflixel-demos.json").read_text())
}
assert len(expected) == 43

for mode in ("stock-openfl", "openfl-flight"):
    runs = root / "flixel-runs"
    for runtime, suffixes in (("hl", ("-hl",)), ("cpp", ("-cpp", "-cpp-tail"))):
        rows = []
        for suffix in suffixes:
            source = runs / f"linux-{mode}{suffix}" / "result.json"
            rows.extend(row for row in json.loads(source.read_text()) if row["runtime"] == runtime)
        if runtime == "cpp":
            unique = {(row["name"], row["host"]): row for row in rows}
            for resume in sorted(runs.glob(f"linux-{mode}-cpp-resume-*/result.json")):
                for row in json.loads(resume.read_text()):
                    unique[(row["name"], row["host"])] = row
            rows = list(unique.values())
        for host in ("sdl", "winit"):
            cases = [row for row in rows if row["host"] == host]
            assert len(cases) == len(expected), (mode, runtime, host, len(cases))
            assert {case["name"] for case in cases} == expected
            assert all(case["reference"]["result"] == case["candidate"]["result"] == "PASS" for case in cases)
            divergent = {case["name"] for case in cases if case["comparison"]["result"] == "KNOWN DIVERGENCE"}
            assert divergent == {"FlxSpriteFilters"}, (mode, runtime, host, divergent)
            assert all(case["comparison"]["result"] == "PASS" for case in cases if case["name"] not in divergent)
            print(mode, runtime, host, "43/43 with one known artwork divergence")
    browser = runs / f"html5-{mode}"
    rows = {row["name"]: row for row in json.loads((browser / "result.json").read_text())}
    assert set(rows) == expected
    attempts = ("replay",) if mode == "stock-openfl" else ("replay", "replay2", "replay3")
    for attempt in attempts:
        replay_file = runs / f"html5-{mode}-{attempt}" / "result.json"
        rows.update((row["name"], row) for row in json.loads(replay_file.read_text()))
    assert all(case["reference"]["result"] == case["candidate"]["result"] == "PASS" for case in rows.values())
    assert {case["name"] for case in rows.values() if case["comparison"]["result"] != "PASS"} == {"FlxSpriteFilters"}
    assert rows["FlxSpriteFilters"]["comparison"]["result"] == "KNOWN DIVERGENCE"
    print(mode, "browser", "43/43 after replay with one known artwork divergence")
