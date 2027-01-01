# openfl-flight

This repository holds two Haxe libraries over [Flight](https://github.com/flighthq/flight):

| Directory | Haxelib | What it is |
| --- | --- | --- |
| [`openfl/`](openfl) | `openfl` | openfl-flight: the OpenFL 9.6.0 public API on Flight. Depends on lime, as stock OpenFL does. |
| [`lime/`](lime) | `lime` | lime-flight: the Lime 8.4.0 public API, the `lime` tools and the Flight host layer (native bindings and app build tooling). Works without openfl-flight. |

`lime/native/flight/` holds the Flight patches and native overlays lime-flight's tools build Flight's desktop
library with; `test/`, `scripts/` and `agents/` serve the whole repository. See
[agents/repo-layout.md](agents/repo-layout.md).

## Get started

You need Haxe 4.3 (with Neko, which its installers include), Node.js with npm, and Git. A Linux build also needs Rust
(through rustup, from <https://rustup.rs>) and a C and C++ compiler with make the first time, when lime-flight's tools
build Flight's library. CMake, which only SDL's source build uses, is fetched at a pinned version and cached; you need not
install it. Before compiling anything, the build checks these and lists every missing one with the command that
installs it. HashLink builds need no HashLink installed: as stock Lime does, lime-flight builds HashLink from its
source (in `lime/native/hashlink`) the first time and copies it beside the application (Lime's config value
`HL_PATH` names another HashLink build). hxcpp builds need the hxcpp haxelib; `lime setup`, below, installs
libhxcpp and points hxcpp at it, as stock Lime 8.4.0's does (see [The C++ toolchain](#the-c-toolchain)).

Install Flight's Haxe bindings, flight 0.8.0, from lib.haxe.org, clone openfl-flight, and register its two libraries:

```sh
haxelib install flight 0.8.0
git clone https://github.com/flighthq/openfl-flight
haxelib dev openfl "$PWD/openfl-flight/openfl"
haxelib dev lime "$PWD/openfl-flight/lime"
```

lime-flight builds its own Flight library (Flight with this repository's patches), not the one the flight haxelib
ships, so the first build also fetches flight-hx's build tools at its 0.8.0 tag, with Git, and Flight's source at the
commit flight-hx pins, into lime-flight's cache, and installs flight-hx's Node packages there once with `npm ci`
(TypeScript, which generates Flight's bindings for every native build, and esbuild, the html5 bundler). That copy is put
in place only once it is complete, so an interrupted first build leaves nothing half-done; the next build fetches it
again, with no cache to clear by hand. lime-flight checks
the flight haxelib's bindings by content against
[lime/tools/flight/flight-pin.mjs](lime/tools/flight/flight-pin.mjs), and stops with the command to run when they are
not flight 0.8.0's. A flight-hx clone at the 0.8.0 tag (`haxelib dev flight <clone>`, after `npm ci` and
`npm run rehydrate` there) works the same way and is used as it is.

Install the `lime` and `openfl` commands as stock Lime and OpenFL do (each asks before installing its command, and
prints the commands to run by hand if you answer no). As with `haxelib dev` copies of stock Lime and OpenFL, setup
needs the samples haxelibs installed first; it installs libhxcpp itself:

```sh
haxelib install lime-samples
haxelib install openfl-samples
haxelib run lime setup
haxelib run openfl setup
```

Then create, build and run an OpenFL or Lime project as with stock OpenFL:

```sh
openfl create project MyProject
cd MyProject
lime test html5
lime test linux -hl
lime test linux
```

`lime --version` and `openfl --version` print 8.4.0 and 9.6.0, the releases these stand in for. Without the commands,
`haxelib run lime …` works the same.

Nothing else is set up by hand:

- **The browser** compiles against the flight haxelib's bindings and bundles Flight's source at the commit flight-hx
  pins, from lime-flight's copy of flight-hx (or the registered clone).
- **Linux** links Flight's desktop library. The first Linux build of a pin builds it, with Flight's release profile,
  from lime-flight's copy of flight-hx (or the registered clone) and openfl-flight's patches, into `lime/.native/` in the openfl-flight clone
  (ignored by Git). Later builds reuse it until the pin, the patches or the build scripts change. Pass
  `-Dflight_native=<dir>` to use a prebuilt Flight desktop package instead. `lime rebuild linux` (`lime rebuild hl` for
  the HashLink adapter) builds it again, as stock Lime's rebuilds its native library.
- **The `lime` tools** compile once to Neko in `lime/.cache/` and need neither stock Lime nor any other haxelib.
  `lime rebuild tools` compiles them again.
- **Settings** come from the project, `-D` defines and Lime's config (`lime config NAME value`), as stock Lime's do:
  Lime's config values `FLIGHT_NATIVE_CACHE` and `FLIGHT_NATIVE_JOBS` (`lime config FLIGHT_NATIVE_CACHE <dir>`), or
  else `-Dflight_native_cache` and `-Dflight_native_jobs`, set where and how many at once the HashLink bindings' vendored libraries compile.
- **A wrong flight** stops the build: a flight haxelib whose bindings are not flight 0.8.0's, or a flight-hx clone at
  another commit, with the command that fixes it.

openfl declares lime and flight as its dependencies, and lime declares flight, as stock OpenFL depends on Lime;
both use Flight's bindings directly as well.

### The C++ toolchain

`lime setup` installs the newest libhxcpp from lib.haxe.org and runs its setup, which points the `hxcpp` haxelib at
it for every project on the machine, as stock Lime 8.4.0's setup does (`haxelib run libhxcpp off` goes back to stock
hxcpp). The gate and CI build C++ on libhxcpp at the version in [.libhxcpp-version](.libhxcpp-version), set up the
same way, and `node scripts/check-libhxcpp-pin.mjs` stops a gate run on any other hxcpp:

```sh
haxelib install libhxcpp "$(cat .libhxcpp-version)"
haxelib run libhxcpp setup
```

The pin is the newest libhxcpp on lib.haxe.org, so that the gate tests what setup gives users. When a newer one is
released, moving the pin is a deliberate change: update `.libhxcpp-version`, re-capture the stock C++ results the
gate compares with (the Lime unit suite's `test/harness/lime/stock/lime-8.4.0-cpp.log` and the OpenFL suite's
`test/harness/openfl-suite/stock/9.6.0-stock-cpp.json`) and run the gate. The HaxeFlixel check builds its stock
reference in each run with the same hxcpp.

### Without the lime tools

Compile with Haxe directly against the same registrations. For the browser:

```sh
haxe -lib flight -lib openfl -cp src -main Main -D html5 -D flight_esm -js public/app.mjs
```

The OpenFL haxelib macro runs the Flight ESM generator and bundles the patched Flight source. Load `app.mjs` with
`<script type="module" src="./app.mjs"></script>`. For HashLink and hxcpp, get the desktop package lime-flight's tools build
and register it as flight for the compile:

```sh
node openfl-flight/lime/tools/flight/flight-native.mjs --hashlink   # prints the package directory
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

Set `OPENFL_HAXELIB_REFERENCE` to an unmodified OpenFL 9.6.0 haxelib checkout if
the exact package is unavailable through `haxelib libpath openfl:9.6.0`.
The npm route stays on the published `openfl` 9.5.2 package until openfl-js
publishes 9.6.0.
Use that source to produce the portable snapshot from the OpenFL adapter root.
With the source available, the check also captures it and fails if the
committed snapshot differs, so the snapshot and source modes check the same
surface (parsed with Lime defined, as OpenFL is used over Lime).

```sh
node scripts/check-public-api.mjs "$OPENFL_NPM_REFERENCE" build/public-api-diff.txt --write-snapshot
```

The comparison writes its report even when drift makes the command fail.
Commit the generated `test/fixtures/openfl-9.6.0-public-api.json` to enable
offline checks without the full source checkout. When both the source and
snapshot are unavailable, the gate writes an incomplete report from the npm
release's Haxe externs and TypeScript declarations and returns a failure.
