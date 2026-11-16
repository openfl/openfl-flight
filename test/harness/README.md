# Compatibility harness

The harness compiles the same scenario sources against either OpenFL 9.5.2 or
openfl-flight. Run all commands from the repository root.

Capture reference fixtures with the pinned OpenFL release:

```sh
haxe test/harness/capture.hxml
```

Capture mode pins Lime 8.3.2, the release paired with OpenFL 9.5.2. Both
haxelibs must be installed before running the command.

Compare openfl-flight with the committed fixtures:

```sh
haxe test/harness/compare.hxml
```

Compare mode resolves `openfl.*` only from the repository's `src/` tree. A
scenario for an OpenFL type that has not been implemented yet therefore fails at
compile time instead of silently falling back to the reference OpenFL library.

Capture mode rewrites the matching files under `test/fixtures/`. Review those
changes before committing them. Compare mode runs every scenario, reports each
failure, and exits nonzero if any observed result differs.

Add scenarios to `harness.Scenarios`. Scenario code must use only the public
`openfl.*` API and return JSON-compatible, deterministic data.

## Incremental package compilation

The default target still registers all 102 scenarios in their original order.
`harness_package` selects comma-separated groups at compile time; excluded
scenario classes are never loaded. `harness_scenario` selects exact fixture names
and can be combined with the package selection. Unknown selectors and empty
intersections are compile errors, so a typo cannot produce a passing empty run.

```sh
haxe test/harness/compare.hxml -D harness_package=geom
haxe test/harness/compare.hxml -D harness_package=geom,errors
haxe test/harness/compare.hxml -D harness_scenario=geom/point
```

Groups normally match the fixture name's first component (`events`, `display`,
`utils`, etc.). `geom` contains seven independent value scenarios: point,
rectangle, matrix, vector3d, color-transform, matrix3d, and utils3d. The existing
`geom/perspective-projection` and `geom/transform` fixtures construct a Stage or
Sprite and belong to `geom-display` for selection purposes. Their names, bodies,
fixtures, and positions in the full run are unchanged. Other package groups may
also have cross-package dependencies; exact scenario selection supports gradual
porting within them.

The Flight 0.6 HashLink port target starts with the seven `geom` scenarios:

```sh
haxe test/harness/compare-hl.hxml
haxe test/harness/compare-hl.hxml -D harness_package=errors
haxe test/harness/compare-hl.hxml -D harness_scenario=geom/point
haxe test/harness/compare-hl.hxml -D harness_package=all
```

`all` removes the corresponding filter when overriding an incremental target.

This is an incremental port entry point, not a claim that the current adapters
already compile with Flight 0.6. Keep a separate haxelib repository for that
checkout while the legacy pin remains in use. See
[`agents/flight-runtime.md`](../../agents/flight-runtime.md) for the native
runtime toolchain and smoke commands. `haxelib dev` exposes Flight's JSON version
as the `flight` compiler define; adapter ports must preserve the legacy branch
with a verified `#if (flight >= "0.6.0")` guard.

Run registration plumbing checks with `python3 test/harness/registration_test.py`.
They compile the real registry/macro with inert scenarios and poison excluded
classes to verify that filtering happens before typing.
