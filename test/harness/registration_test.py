"""Compile the real registration macro with inert scenarios and poisoned exclusions."""

from pathlib import Path
import json
import re
import shutil
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[2]
GEOM = [
    "geom/point", "geom/rectangle", "geom/matrix", "geom/vector3d",
    "geom/color-transform", "geom/matrix3d", "geom/matrix3d-inversion", "geom/utils3d",
]


class RegistrationTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.src = Path(self.temp.name)
        self.harness = self.src / "harness"
        self.harness.mkdir()
        original = ROOT / "test/harness/src/harness"
        for name in ("Scenarios.hx", "Scenario.hx", "ScenarioRegistration.hx"):
            shutil.copyfile(original / name, self.harness / name)
        self.entries = re.findall(
            r'name: "([^"]+)",\s+run: harness\.scenarios\.(\w+)\.(\w+)',
            (original / "Scenarios.hx").read_text(),
        )
        (self.src / "RegistrationList.hx").write_text(
            'class RegistrationList { static function main() { '
            'Sys.println(haxe.Json.stringify([for (s in harness.Scenarios.all()) s.name])); } }\n'
        )

    def compile(self, *defines, allowed=None):
        directory = self.harness / "scenarios"
        directory.mkdir()
        methods_by_class = {}
        for name, cls, method in self.entries:
            methods = methods_by_class.setdefault(cls, set())
            if allowed is None or name in allowed:
                methods.add(method)
        for cls, methods in methods_by_class.items():
            members = " ".join(
                f"public static function {method}():Dynamic return null;" for method in sorted(methods)
            )
            content = f"package harness.scenarios; class {cls} {{ {members} }}\n"
            if not methods:
                content = f'#error "Excluded scenario class was typed: {cls}"\n'
            (directory / (cls + ".hx")).write_text(content)
        args = ["haxe", "-cp", str(self.src), "-main", "RegistrationList", "--interp"]
        for define in defines:
            args += ["-D", define]
        return subprocess.run(args, text=True, stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT, timeout=20)

    def names(self, result):
        self.assertEqual(result.returncode, 0, result.stdout)
        return json.loads(result.stdout)

    def test_default_registers_every_fixture_in_original_order(self):
        names = self.names(self.compile("flight=0.6.0"))
        fixture_root = ROOT / "test/fixtures"
        fixtures = {
            p.relative_to(fixture_root).with_suffix("").as_posix()
            for p in fixture_root.glob("*/**/*.json")
            if not p.name.endswith(".browser.json")
        }
        # Some fixtures belong to dedicated native or browser probes.
        self.assertFalse(set(names) - fixtures, "Every registered scenario needs a fixture")
        self.assertEqual(len(names), len(set(names)), "Scenario names must be unique")
        self.assertEqual(names, [name for name, _, _ in self.entries])

    def test_geom_does_not_type_display_dependent_scenarios(self):
        self.assertEqual(self.names(self.compile("harness_package=geom", allowed=GEOM)), GEOM)

    def test_all_overrides_an_incremental_target(self):
        names = self.names(self.compile("harness_package=all", "flight=0.6.0"))
        self.assertEqual(names, [name for name, _, _ in self.entries])

    def test_lzma_selection_requires_a_codec(self):
        name = "utils/byte-array-lzma"
        result = self.compile(f"harness_scenario={name}")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(f'Unknown harness_scenario "{name}"', result.stdout)

    def test_reference_interp_capture_skips_amf(self):
        name = "utils/byte-array-amf"
        result = self.compile("harness_capture", f"harness_scenario={name}")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(f'Unknown harness_scenario "{name}"', result.stdout)

    def test_display_dependent_geometry_is_explicit(self):
        expected = ["geom/perspective-projection", "geom/transform"]
        self.assertEqual(self.names(self.compile("harness_package=geom-display", allowed=expected)), expected)

    def test_multiple_packages_preserve_registration_order(self):
        expected = GEOM + ["errors/error", "errors/subclasses"]
        self.assertEqual(self.names(self.compile("harness_package=geom,errors", allowed=expected)), expected)

    def test_single_scenario_does_not_type_other_scenarios(self):
        expected = ["geom/point"]
        self.assertEqual(self.names(self.compile("harness_scenario=geom/point", allowed=expected)), expected)

    def test_native_blocker_is_registered_without_typing_legacy_code(self):
        name = "net/shared-object"
        result = self.compile("harness_compare", "openfl_flight_native_host",
                              f"harness_scenario={name}", allowed=[])
        self.assertEqual(self.names(result), [name])

    def test_unknown_package_is_an_error(self):
        result = self.compile("harness_package=goem")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('Unknown harness_package "goem"', result.stdout)

    def test_unknown_scenario_is_an_error(self):
        result = self.compile("harness_scenario=geom/typo")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('Unknown harness_scenario "geom/typo"', result.stdout)

    def test_disjoint_selection_is_an_error(self):
        result = self.compile("harness_package=geom", "harness_scenario=errors/error")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Harness selection contains no scenarios", result.stdout)


if __name__ == "__main__":
    unittest.main()
