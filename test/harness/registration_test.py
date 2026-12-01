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
    "geom/color-transform", "geom/matrix3d", "geom/utils3d",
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
            r'name: "([^"]+)",\s+run: harness\.scenarios\.(\w+)\.run',
            (original / "Scenarios.hx").read_text(),
        )
        (self.src / "RegistrationList.hx").write_text(
            'class RegistrationList { static function main() { '
            'Sys.println(haxe.Json.stringify([for (s in harness.Scenarios.all()) s.name])); } }\n'
        )

    def compile(self, *defines, allowed=None):
        directory = self.harness / "scenarios"
        directory.mkdir()
        for name, cls in self.entries:
            content = (
                f"package harness.scenarios; class {cls} {{ "
                "public static function run():Dynamic return null; }\n"
            )
            if allowed is not None and name not in allowed:
                content = f'#error "Excluded scenario was typed: {name}"\n'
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
        names = self.names(self.compile())
        fixtures = {
            str(p.relative_to(ROOT / "test/fixtures").with_suffix(""))
            for p in (ROOT / "test/fixtures").rglob("*.json")
        }
        self.assertEqual(len(names), len(fixtures))
        self.assertEqual(set(names), fixtures)
        self.assertEqual(names, [name for name, _ in self.entries])

    def test_geom_does_not_type_display_dependent_scenarios(self):
        self.assertEqual(self.names(self.compile("harness_package=geom", allowed=GEOM)), GEOM)

    def test_all_overrides_an_incremental_target(self):
        self.assertEqual(self.names(self.compile("harness_package=all")), [name for name, _ in self.entries])

    def test_display_dependent_geometry_is_explicit(self):
        expected = ["geom/perspective-projection", "geom/transform"]
        self.assertEqual(self.names(self.compile("harness_package=geom-display", allowed=expected)), expected)

    def test_multiple_packages_preserve_registration_order(self):
        expected = GEOM + ["errors/error", "errors/subclasses"]
        self.assertEqual(self.names(self.compile("harness_package=geom,errors", allowed=expected)), expected)

    def test_single_scenario_does_not_type_other_scenarios(self):
        expected = ["geom/point"]
        self.assertEqual(self.names(self.compile("harness_scenario=geom/point", allowed=expected)), expected)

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
