# Repository layout

User decision, 2026-12-18: keep the repository `openfl/openfl-flight` and make its
layout symmetric. openfl-flight and lime-flight are separate haxelib libraries
developed in one repository. A read-only `openfl/lime-flight` mirror can later be
split from `lime/` with `git subtree split --prefix lime`, and it becomes the real
repository if lime-flight splits off.

User decision, 2026-12-26: openfl depends on lime, as stock OpenFL does. The
separate `flighthost` library (`host/`) is gone; its contents are sorted into
lime and openfl ([host-sort.md](host-sort.md)), and its thin wrappers over
Flight's C API are proposed to flight-hx
([flight-hx-proposals/](flight-hx-proposals/)).

## Layout

| Path | Haxelib | Contents |
| --- | --- | --- |
| `openfl/` | `openfl` (depends on `lime`, `flight`) | `src` (with `openfl._internal.flight`, the host code only OpenFL uses), `native/` (`local-connection`, `process`), `lib`, `assets`, `include.xml`, `extraParams.hxml`, `haxelib.json`, `run.n` |
| `lime/` | `lime` (depends on `flight`) | `src` (with `lime._internal.flight`, the Flight host layer), `native/` with the C bindings compiled at app build time, the vendored libraries (`native/thirdparty`), HashLink (`native/hashlink`) and the Flight desktop build overlays and patches (`native/flight`), `tools` (the `lime` tools, with the app build scripts in `tools/flight`, including `flight-native.mjs`, which builds Flight's desktop package once into `lime/.native`), `haxelib.json`, `extraParams.hxml`, `run.n` |
| `scripts/`, `test/`, `agents/` | none | repository tooling, harness, records |

`NativeBindingBuild.link` resolves a binding's sources against the library of
the class that declares it (the nearest `haxelib.json` above it), so lime's
bindings come from `lime/native` and openfl's from `openfl/native`. The vendored
libraries and HashLink always come from lime.

## History

- **2026-12-18:** the repository moved to `openfl/`, `lime/` and `host/`
  (`dd900e04` renames, `b7c06167` path fixes and the `flighthost` dependency).
  `check-haxelib-wrap.sh web-package` installed each library alone from an
  archive of its directory.
- **2026-12-26:** `host/` was sorted into `lime/` and `openfl/`. The install is
  three dev lines: openfl, lime and flight.

## Native names

The HashLink bindings keep their `flighthost_*` library and C symbol names
(`flighthost_curl.hdll`, `flighthost_process.h`), and lime-flight's overlays in
Flight's library keep their `openfl_*` symbols. They are internal, and renaming
them touches every binding's C source, so they are renamed when the native code
is restructured for the Flight 0.8.0 sidecar (review, 2026-12-26).

## Open

- **Publishing.** The libraries are named `openfl` and `lime`, as the APIs they
  provide (user decision, 2026-12-25); the user decides when to publish.
- **Version pinning.** The `haxelib.json` versions move together, with exact
  dependency versions once there is a first release.
