"""Exercise conformance reporting without Haxe, sample downloads, or real builds."""

from pathlib import Path
import os
import shutil
import subprocess
import tempfile
import unittest


class ConformanceReportingTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.test_dir = self.root / "test"
        self.test_dir.mkdir()
        self.script = self.test_dir / "conformance.sh"
        shutil.copyfile(Path(__file__).with_name("conformance.sh"), self.script)
        self.samples = self.test_dir / "openfl-samples"
        self.samples.mkdir()
        self.bin = self.root / "bin"
        self.bin.mkdir()
        haxelib = self.bin / "haxelib"
        haxelib.write_text(
            '#!/bin/sh\n'
            'printf "%s\\n" "${CONFORMANCE_TEST_OUTPUT:-}"\n'
            'exit "${CONFORMANCE_TEST_EXIT:-0}"\n'
        )
        haxelib.chmod(0o755)
        self.bash = shutil.which("bash")

    def sample(self, name="features/display/Example", xml="<project />"):
        project = self.samples / name / "project.xml"
        project.parent.mkdir(parents=True)
        project.write_text(xml)

    def run_suite(self, target="html5", **variables):
        env = dict(os.environ, PATH=str(self.bin) + os.pathsep + os.defpath)
        # Host shell startup hooks must not replace the isolated test PATH.
        env.pop("BASH_ENV", None)
        env.pop("ENV", None)
        env.update(variables)
        return subprocess.run(
            [self.bash, str(self.script), target], env=env, text=True,
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=10,
        )

    def test_success(self):
        self.sample()
        result = self.run_suite()
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertIn("pass: 1  fail: 0  xfail: 0  skip: 0", result.stdout)

    def test_failed_build_without_haxe_diagnostic(self):
        self.sample()
        result = self.run_suite(CONFORMANCE_TEST_EXIT="7", CONFORMANCE_TEST_OUTPUT="linker unavailable")
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn("FAIL (exit 7)", result.stdout)
        self.assertIn("linker unavailable", result.stdout)
        self.assertIn("pass: 0  fail: 1", result.stdout)

    def test_silent_failed_build(self):
        self.sample()
        result = self.run_suite(CONFORMANCE_TEST_EXIT="9")
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn("pass: 0  fail: 1", result.stdout)

    def test_diagnostic_with_success_exit_and_long_output(self):
        self.sample()
        result = self.run_suite(CONFORMANCE_TEST_OUTPUT="Error: compile failed\n" + "log\n" * 20000)
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn("pass: 0  fail: 1", result.stdout)

    def test_known_failure_and_missing_dependency(self):
        self.sample("demos/NyanCat")
        self.sample("features/animation/Tween", '<haxelib name="actuate" />')
        result = self.run_suite(CONFORMANCE_TEST_EXIT="2")
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertIn("pass: 0  fail: 0  xfail: 1  skip: 1", result.stdout)

    def test_missing_samples_does_not_download(self):
        self.samples.rmdir()
        result = self.run_suite()
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn("missing sample checkout", result.stdout)
        self.assertFalse(self.samples.exists())

    def test_empty_samples(self):
        result = self.run_suite()
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn("no sample project.xml", result.stdout)

    def test_empty_targets(self):
        self.sample()
        result = self.run_suite("  ")
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn("at least one conformance target", result.stdout)

    def test_missing_haxelib(self):
        self.sample()
        # Only dirname is needed before the haxelib preflight.
        (self.bin / "haxelib").unlink()
        (self.bin / "dirname").symlink_to(shutil.which("dirname"))
        result = self.run_suite(PATH=str(self.bin))
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn("haxelib is not on PATH", result.stdout)


if __name__ == "__main__":
    unittest.main()
