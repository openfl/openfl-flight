# Pinned OpenFL suites

The two [vendored test trees](vendor) are byte copies of their upstream
`tests/` directories. [Source pins](../vendored-sources.json) record the
OpenFL source archives, utest, and the stock Lime 8.4 release and dependencies.
The runner checks each archive against its pinned hash.
Each build checks the actual OpenFL, Lime, and utest class paths. The runner
copies the selected projects to disposable directories. A wrapper includes
the original `project.xml` and supplies a deterministic output directory and
Lime's default `MyApplication` name when upstream omits the file name.

Use the project's pinned Haxe, hxcpp, hxp and format setup. Pass local
library roots with `--library NAME=PATH`. Every route takes the verified
stock Lime 8.4.0 release ZIP with `--lime84`; stock routes also take its
offline dependency ZIPs with `--library`. The Flight native route uses an extracted desktop SDK.
Flight Chromium uses the matching Flight package and a clean `--flight-hx`
checkout. Set `--chromium` to the configured Chromium executable or wrapper.
Flight web routes need WebGL2. Where SwiftShader cannot start, as in the
project containers, pass [chromium-flight.sh](../chromium-flight.sh) as
`--chromium` (or as `CHROMIUM` for the other browser checks) and set
`CHROMIUM_BINARY` to the real Chromium. It drops the SwiftShader flags and
uses ANGLE over the system GL under Xvfb. Stock routes do not need WebGL2.
Set `TMPDIR` to a directory on a filesystem with space for the compiler and
browser outputs when the system temporary directory is small.

```sh
suite=test/harness/openfl-suite/run.py
python3 "$suite" 9.6.0 stock-hl build/openfl-suite/geom-stock geom \
  --lime84 "$SUITE_LIME84" --openfl-archive "$SUITE_OPENFL960" \
  --utest-archive "$SUITE_UTEST" --library "hxp=$SUITE_HXP" \
  --library "format=$SUITE_FORMAT" --library "hxcpp=$SUITE_HXCPP"

python3 "$suite" 9.6.0 flight-sdl-hl build/openfl-suite/geom-flight geom \
  --lime84 "$SUITE_LIME84" --flight-hx "$FLIGHT_HX_ROOT" \
  --utest-archive "$SUITE_UTEST" --library "hxp=$SUITE_HXP" \
  --library "format=$SUITE_FORMAT" --library "hxcpp=$SUITE_HXCPP" \
  --stock-results build/openfl-suite/geom-stock/results.json
```

The gate runs every 9.6.0 project with `gate-suite.sh <route> <output>` on `flight-sdl-hl`, `flight-sdl-cpp`,
`flight-chromium` and `flight-lime-chromium`, each against the stock results committed in
`stock/9.6.0-stock-<runtime>.json` (the browser routes pair with `stock-chromium`), and every 9.5.3 project on
`flight-npm-esm` against `stock/9.5.3-stock-chromium.json`, since the npm route stays on the published 9.5.2 package. Those are this runner's
`results.json` from a stock route over every project, regenerated only on a re-pin (9.6.0: 2026-12-31 to
2027-01-01). `stock-cpp` is recorded on libhxcpp 6.2.2, the pinned C++ toolchain (README, "The C++ toolchain"). A library given as `hxcpp=<libhxcpp>` is registered as `libhxcpp setup` leaves it, as libhxcpp
with hxcpp pointed at it. `SUITE_PINS` names the directory
of pinned archives; Flight routes take the flight-hx clone registered as `flight` (`--flight-hx`, default
`FLIGHT_HX_ROOT`), from which lime-flight's tools build their own Flight binary, as for any application, and a Flight
HashLink export runs on the runtime lime-flight ships beside it. A project stock gives no usable report on is listed but does
not gate, since stock passes nothing there: `functional` does not build on any stock route, and `multiwindow` and
`nativewindow` report no cases in Chromium.

The native route names cover `stock-hl`, `stock-cpp`, `flight-sdl-hl`,
`flight-sdl-cpp`, `flight-winit-hl` and `flight-winit-cpp`. Browser route names
are `stock-chromium` and `flight-chromium`. The editions are `9.6.0` (the Haxe-route reference) and `9.5.3` (the
npm route). Separate output directories preserve first attempts and retries.

`flight-lime-chromium` builds the unchanged OpenFL 9.6.0 source archive over
lime-flight and the Flight web package, the stock-OpenFL-over-lime-flight
parity gate. [lime-browser.sh](lime-browser.sh) runs it and the paired
HaxeFlixel demos with repository-relative inputs.

`flight-npm-esm` compiles against the Haxe externs shipped in the built
Flight npm package and resolves the test's OpenFL imports from its `lib-esm`.
The package build copies those externs from the checked OpenFL 9.5.2 npm
archive, with the substitutions listed in the [npm guide](../../../scripts/npm/README.md#haxe-extern-compatibility).
The runner still checks the archive hash. The Chromium result provides the
same edition's paired stock baseline. Extern gaps are recorded in `build.log`.

```sh
python3 "$suite" 9.5.3 flight-npm-esm build/openfl-suite/errors-npm errors \
  --lime84 "$SUITE_LIME84" --utest-archive "$SUITE_UTEST" \
  --flight-hx "$FLIGHT_HX_ROOT" --npm-reference "$OPENFL_NPM_ARCHIVE" \
  --npm-package "$OPENFL_FLIGHT_NPM" \
  --stock-results build/openfl-suite/errors-stock-chromium/results.json
```

On the first verification, the unmodified 9.5.2 `geom` suite reported 145
passes and two skips on stock HashLink. Flight SDL HashLink passed all 145
paired cases. Stock Chromium also reported 145 passes and two skips.

The reporter observes utest's runner and records each `package.Class.method`
with its result and details. The same edition and runtime supply the paired
stock-passing cases. Candidate failures and absent
cases are reported by identity. Target-only cases, stock skips and
no-assertion cases remain visible in `results.json`. A build or runtime
failure keeps its raw exit status and log. The runner writes a row for every
requested project and exits nonzero on a paired defect or an unreported
build/runtime failure.

Some 9.6.0-dev tests read OpenFL's private implementation (`#if !flash` white-box tests). List
each such test method in `internal-tests.json` with `edition`, `project`, `file`, `case`, the
`member` it reads and `reason` ("tests OpenFL internals"). On Flight routes the runner removes the
method from its temporary copy of the project, never from `vendor/`, and reports the case as
`not-applicable` outside the paired denominator. It stops if a listed method no longer exists or no
longer references its member, so the list cannot go stale. Stock routes run every method.
When the private access sits in a shared helper, `setup` or `teardown`, list that method with
`"kind": "shared"` and its `member`, and list each test that depends on it with `via` (the helper it
calls) instead of `member`. The runner removes a shared method only when every dependent test in
the class is listed, and stops otherwise.

A test class that compiles only under a define the Lime-free routes never set, such as Lime's
`lime_cairo`, is listed once with `"kind": "requires-define"`, its `define`, and the class name as
`case` (for example "requires Lime (lime_cairo)" as the reason). Nothing is removed. The runner reads
the defines from the project's generated hxml after the build: where the define is absent, the class's
stock cases are reported not applicable with that reason; where it is set, they gate like any other
case. The runner stops if the class no longer exists or is no longer compiled only under that define.

An entry may add `routes`, a list of route names, to apply only there. The npm ESM route compiles
against the Haxe externs the package ships, so a private member such as `TextField.__offsetX` is
absent there while the routes that compile openfl-flight's source still reach it and run the test.
A whole class that names a missing type at file level, such as an `_internal` import or a Lime type,
is listed once with `"kind": "class"`, the class name as `case`, that type as `member`, and `routes`.
The runner deletes the class file and its one `runner.addCase(new …())` line from the copy, and reports
the class's stock cases not applicable. A test entry may also name an `import` that only it used: the
runner removes that import line after removing the listed tests, and stops if the remaining file still
names the type. Lime-only public API, such as `Stage.window`, uses the same entries with a
"requires Lime (…)" reason, because the npm package carries no Lime.
A whole project that does not apply on a route is listed once with `"kind": "project"`, `"case": "*"`
and `routes`: the runner does not build it there and reports its stock cases not applicable. The npm
route uses this for OpenFL 9.6's `xml` project, because the npm package keeps the OpenFL 9.5.2 contract
until upstream publishes a 9.6 npm package.

For a measured Flash difference, add an entry to `flash-divergences.json`
with `edition`, `project`, `case`, `routes`, `details`, `reference`, `reason`
and `proposal`. Use the observed failure details, a Flash reference, and a
link to the upstream test proposal. The runner labels the exact matching
failure `expected-divergent` and keeps it visible in the report outside the
paired denominator. A passing case or a different failure remains in the
denominator.
