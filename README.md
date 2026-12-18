# openfl-flight

This repository holds three Haxe libraries over [Flight](https://github.com/flighthq/flight):

| Directory | Haxelib | What it is |
| --- | --- | --- |
| [`openfl/`](openfl) | `openfl-flight` | The OpenFL 9.5.2 public API on Flight. Works without Lime. |
| [`lime/`](lime) | `lime` | lime-flight: the Lime public API and `lime` tools on Flight. Works without openfl-flight. |
| [`host/`](host) | `flighthost` | The Flight host layer both depend on: native bindings and app build tooling. |

`native/` holds the Flight patches and native overlays used to build the desktop
Flight package; `test/`, `scripts/` and `agents/` serve the whole repository.
See [agents/repo-layout.md](agents/repo-layout.md).

## Build an application with Haxe

Use a clean Flight-hx checkout at the `flightHxCommit` in
[host/scripts/flight-pin.mjs](host/scripts/flight-pin.mjs) with its local dependencies prepared,
including its locked Flight source and esbuild. Set `FLIGHT_HX_ROOT` to its
absolute path and put Node.js and Haxe on `PATH`. Register this checkout as a
Haxe library, with the shared host library it depends on.

```sh
haxelib dev flighthost /absolute/path/to/openfl-flight/host
haxelib dev openfl-flight /absolute/path/to/openfl-flight/openfl
```

For lime-flight, register `lime/` as `lime` the same way.

### HTML5

If you need a Flight Haxe package for this target, generate the web externs
from the pinned Flight-hx checkout and extract its externs-only package.

```sh
node "$FLIGHT_HX_ROOT/tools/externs/generate.mjs"
node "$FLIGHT_HX_ROOT/tools/package-haxelib.mjs" --externs-only --out "$PWD/flight-web.zip"
unzip -q flight-web.zip -d flight-web
haxelib dev flight "$PWD/flight-web"
haxe -lib flight -lib openfl-flight -cp src -main Main -D html5 -D flight_esm -js public/app.mjs
```

The OpenFL haxelib macro runs the Flight ESM generator and bundles the
patched Flight source automatically. Load `app.mjs` in your page with
`<script type="module" src="./app.mjs"></script>` and serve the page and assets
from your application's web server.

### HashLink and hxcpp

Build the patched desktop Flight package once from the OpenFL checkout or
use an extracted desktop package built by the same command for your platform.
Pass the directory containing HashLink's `hl.h`.

```sh
node scripts/build-flight-desktop.mjs "$FLIGHT_HX_ROOT" /absolute/path/to/hashlink/src "$PWD/flight-desktop"
haxelib dev flight "$PWD/flight-desktop"
```

Then compile from your application directory. Use the matching HashLink
runtime or the installed hxcpp toolchain.

```sh
haxe -lib flight -lib openfl-flight -cp src -main Main -D desktop -hl build/hl/app.hl
haxe -lib flight -lib openfl-flight -cp src -main Main -D desktop -cpp build/cpp
```

The desktop compiler macro selects the OpenFL bindings from the registered
package, and Flight stages the native runtime files alongside the build.
The [desktop build and timing notes](test/display-smoke/README.md#sdl-and-winit-pointer-probe)
describe the SDK profile and how to verify the native library your app loads.
Rebuild the desktop package when the Flight pin or its OpenFL patches change.
The [patch register](agents/flight-gaps.md#flight-source-patches) lists the
carried changes. The [integration gate](test/flight-app/gate.sh) applies all
registered patches to clean pinned sources and tests wrapping in an app built
with the same haxelib commands.

## Check the public API

The integration gate compares public Haxe declarations across browser,
desktop, Flash/AIR, mobile, and eval profiles. It reports missing and changed
declarations and additions absent from the
[allowlist](test/fixtures/openfl-public-api-allowlist.json). Property accessors
and declaration metadata are part of the comparison. Files in underscore-prefixed
implementation packages and private types are outside the public surface.

Set `OPENFL_952_HAXELIB` to an unmodified OpenFL 9.5.2 haxelib checkout if
the exact package is unavailable through `haxelib libpath openfl:9.5.2`.
Use that source to produce the portable snapshot from the OpenFL adapter root.

```sh
node scripts/check-public-api.mjs "$OPENFL_NPM_REFERENCE" build/public-api-diff.txt --write-snapshot
```

The comparison writes its report even when drift makes the command fail.
Commit the generated `test/fixtures/openfl-9.5.2-public-api.json` to enable
offline checks without the full source checkout. When both the source and
snapshot are unavailable, the gate writes an incomplete report from the npm
release's Haxe externs and TypeScript declarations and returns a failure.
