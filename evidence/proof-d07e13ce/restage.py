from pathlib import Path
import difflib
import importlib.util
import shutil
import tempfile

current = Path(__file__).resolve().parent
previous = current.parent / "proof-bd739583"

def runner(name, root):
    spec = importlib.util.spec_from_file_location(name, root / "product/test/harness/openfl-suite/run.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module

old, new = runner("old_suite", previous), runner("new_suite", current)
for edition, vendor in new.EDITIONS.items():
    route = "flight-npm-esm"
    previous_entries = old.internal_tests(edition, route)
    current_entries = new.internal_tests(edition, route)
    assert previous_entries == current_entries
    selected = sorted({project for (project, _), entry in current_entries.items()
                       if entry.get("kind") not in ("requires-define", "project", "class")})
    for name in selected:
        with tempfile.TemporaryDirectory() as scratch:
            source = new.HERE / "vendor" / vendor / "tests" / name
            left, right = Path(scratch) / "old", Path(scratch) / "new"
            shutil.copytree(source, left)
            shutil.copytree(source, right)
            old.strip_internal_tests(left, name, previous_entries)
            new.strip_internal_tests(right, name, current_entries)
            before = {f.relative_to(left) for f in left.rglob("*") if f.is_file()}
            after = {f.relative_to(right) for f in right.rglob("*") if f.is_file()}
            assert before == after
            changed = sorted(f for f in before if (left / f).read_bytes() != (right / f).read_bytes())
            print(f"{edition}\t{name}\t{len(changed)}")
            for path in changed:
                print("".join(difflib.unified_diff((left / path).read_text().splitlines(True),
                                                (right / path).read_text().splitlines(True),
                                                f"bd739583/{name}/{path}", f"d07e13ce/{name}/{path}")), end="")
