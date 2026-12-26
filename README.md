# openfl-flight

This repository holds three Haxe libraries over [Flight](https://github.com/flighthq/flight):

| Directory | Haxelib | What it is |
| --- | --- | --- |
| [`openfl/`](openfl) | `openfl` | openfl-flight: the OpenFL 9.5.2 public API on Flight. Works without Lime. |
| [`lime/`](lime) | `lime` | lime-flight: the Lime public API and `lime` tools on Flight. Works without openfl-flight. |
| [`host/`](host) | `flighthost` | The Flight host layer both depend on: native bindings and app build tooling. |

`host/native/flight/` holds the Flight patches and native overlays flighthost builds Flight's desktop
library with; `test/`, `scripts/` and `agents/` serve the whole repository. See
[agents/repo-layout.md](agents/repo-layout.md).

## Get started

You need Haxe 4.3 (with Neko, which its installers include), Node.js and Git. A Linux build also needs Rust
(through rustup, from <https://rustup.rs>) and a C and C++ compiler with make the first time, when flighthost builds
Flight's library. CMake, which only SDL's source build uses, is fetched at a pinned version and cached; you need not
install it. Before compiling anything, the build checks these and lists every missing one with the command that
installs it. HashLink builds need no HashLink installed: as stock Lime does, flighthost builds HashLink from its
source (in `host/native/hashlink`) the first time and copies it beside the application (Lime's config value
`HL_PATH` names another HashLink build). hxcpp builds need the hxcpp haxelib.

Clone openfl-flight, and flight-hx at the commit in [host/scripts/flight-pin.mjs](host/scripts/flight-pin.mjs)
(`flightHxCommit`), and prepare flight-hx's Node packages and its locked Flight source:

```sh
git clone https://github.com/flighthq/openfl-flight
git clone https://github.com/flighthq/flight-hx
git -C flight-hx checkout 211d540c28db787a3e7c520ce5694de3e9199104
(cd flight-hx && npm ci && npm run rehydrate)
```

Register the four libraries:

```sh
haxelib dev openfl "$PWD/openfl-flight/openfl"
haxelib dev lime "$PWD/openfl-flight/lime"
haxelib dev flighthost "$PWD/openfl-flight/host"
haxelib dev flight "$PWD/flight-hx"
```

Then build and run an OpenFL or Lime project as with stock OpenFL:

```sh
haxelib run lime test html5
haxelib run lime test linux -hl
haxelib run lime test linux
```

Nothing else is set up by hand:

- **The browser** compiles against the flight-hx clone's bindings and bundles its locked Flight source.
- **Linux** links Flight's desktop library. The first Linux build of a pin builds it, with Flight's release profile,
  from the registered flight-hx and openfl-flight's patches, into `host/.native/` in the openfl-flight clone
  (ignored by Git). Later builds reuse it until the pin, the patches or the build scripts change. Pass
  `-Dflight_native=<dir>` to use a prebuilt Flight desktop package instead. `lime rebuild linux` (`lime rebuild hl` for
  the HashLink adapter) builds it again, as stock Lime's rebuilds its native library; without lime, use
  `haxelib run flighthost rebuild [hl]`.
- **The `lime` tools** compile once to Neko in `lime/.cache/` and need neither stock Lime nor any other haxelib.
  `lime rebuild tools` compiles them again.
- **Settings** come from the project, `-D` defines and Lime's config (`lime config NAME value`), as stock Lime's do:
  `FLIGHTHOST_NATIVE_CACHE` and `FLIGHTHOST_NATIVE_JOBS` (or `-Dflighthost_native_cache` and
  `-Dflighthost_native_jobs`) set where and how many at once the HashLink bindings' vendored libraries compile.
- **A wrong pin** stops the build with the commit the flight-hx clone has and the one it needs.

openfl and lime declare flighthost as their dependency, and flighthost declares flight; openfl and lime use Flight's
bindings directly as well.

### Without the lime tools

Compile with Haxe directly against the same registrations. For the browser:

```sh
haxe -lib flight -lib openfl -cp src -main Main -D html5 -D flight_esm -js public/app.mjs
```

The OpenFL haxelib macro runs the Flight ESM generator and bundles the patched Flight source. Load `app.mjs` with
`<script type="module" src="./app.mjs"></script>`. For HashLink and hxcpp, get the desktop package flighthost builds
and register it as flight for the compile:

```sh
node openfl-flight/host/scripts/flight-native.mjs --hashlink   # prints the package directory
```

The [desktop build and timing notes](test/display-smoke/README.md#sdl-and-winit-pointer-probe) describe the package and
how to verify the native library your app loads. The [patch register](agents/flight-gaps.md#flight-source-patches)
lists the carried changes.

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
