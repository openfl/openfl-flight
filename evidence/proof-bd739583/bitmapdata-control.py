import importlib.util
from pathlib import Path
import re

spec = importlib.util.spec_from_file_location("openfl_suite", Path("test/harness/openfl-suite/run.py"))
suite = importlib.util.module_from_spec(spec)
spec.loader.exec_module(suite)
strip_original = suite.strip_internal_tests

def strip_with_control(project, name, internals):
    strip_original(project, name, internals)
    if name != "bitmapdata":
        return
    path = project / "src/BitmapDataTest.hx"
    text = path.read_text()
    pattern = r"(?m)^[ \t]*#if !lime\s+@Ignored\s+#end\s+(?=public function test_new_\()"
    control, count = re.subn(pattern, "\t", text)
    assert count == 1
    print("Detached @Ignored annotation immediately above BitmapDataTest.test_new_ in the temporary project copy.", flush=True)
    path.write_text(control)

suite.strip_internal_tests = strip_with_control
suite.main()
