# Repository layout plan

User decision, 2026-12-18: keep the repository `openfl/openfl-flight` and make its
layout symmetric. openfl-flight and lime-flight are separate haxelib libraries
developed in one repository, with their shared host layer as a third library. A
read-only `openfl/lime-flight` mirror can later be split from `lime/` with
`git subtree split --prefix lime`, and it becomes the real repository if
lime-flight splits off.

## Target layout

| Path | Haxelib | Contents |
| --- | --- | --- |
| `openfl/` | `openfl` | `src`, `lib`, `assets`, `include.xml`, `extraParams.hxml`, `haxelib.json`, `run.n` |
| `lime/` | `lime` | today's `lime-flight/`: `src`, `tools`, `haxelib.json`, `extraParams.hxml`, `run.n` |
| `host/` | `flighthost` | `src/flighthost` (today's `shared/src`), `native/` with the C bindings compiled at app build time and `native/flight/` with the Flight desktop build overlays and patches (`desktop-*`, `compression`, `cargo-dev-profile.toml`), and `scripts/` with the app build tooling both libraries call, including `flight-native.mjs`, which builds Flight's desktop package once into the ignored `host/.native/` (2026-12-25) |
| `scripts/`, `test/`, `agents/` | none | repository tooling, harness, records |

### What moves into `host/`

- `shared/src/flighthost` → `host/src/flighthost`.
- App-build C bindings that `flighthost.NativeBindingBuild.link` compiles:
  `native/{audio,bitmap,cairo,stage3d,vorbis}` and `shared/native/{curl,process,local-connection}` → `host/native/`.
  `NativeBindingBuild` then resolves paths from the `host/` root.
- App-build scripts used by both libraries: `build-flight-app.mjs`,
  `stage-flight-runtime-file.mjs`, `bundle-flight-html5.mjs`,
  `flight-esm-runtime.mjs`, `flight-web-bundle.mjs`, and the pin constants
  (`flightPackageVersion`, `flightHxCommit`, `flightSourceCommit`) split out of
  `scripts/flight-source-patches.mjs` into `host/scripts/flight-pin.mjs`.
  The root `flight-source-patches.mjs` keeps the patch lists and re-exports the pin.

## Couplings to remove

1. **Relative class paths.** `ExtraParamsMacro` and lime's `FlightDefines` add
   `../../../../shared/src`. Replace them with a `flighthost` haxelib dependency
   in both `haxelib.json` files and in `include.xml`.
2. **`Html5Esm` finds `../../../scripts/bundle-flight-html5.mjs`.** Resolve it from
   the `flighthost` library instead.
3. **lime tools assume the checkout.** `FlightPlatform` runs
   `<repo>/scripts/build-flight-app.mjs`, and that script adds `-cp <repo>/src` for
   the OpenFL frontend. Resolve the script from `flighthost`, and take OpenFL's
   class path from the project's `<haxelib name="openfl"/>` instead of the checkout.
4. **The suite runner symlinks root entries** (`src`, `shared`, `native`, `scripts`)
   into a fake OpenFL root. Register `openfl/`, `lime/` and `host/` as libraries.

## Steps

**Status, 2026-12-18:** steps 1 to 5 are done (`dd900e04` renames, `b7c06167` path fixes and the `flighthost` dependency). `run.n` needed no rebuild. `check-haxelib-wrap.sh web-package` installs `host/` and `openfl/` each alone from an archive of its directory. The shared host check passes, and the 32 host probes match the pre-move run. Pending: the integration matrix rerun, and an archive install check for `lime/` alone.

1. Pure renames in one commit (`git mv` only), so peers' rebases follow them.
2. Path fixes in scripts, tests, harness, workflows, README and agent docs.
   The [verification ledger](verification-ledger.md) is tracked. Raw logs stay in `evidence/` beside the repo.
3. `flighthost` as a dependency; remove the relative class paths (couplings 1–3).
4. Rebuild `openfl/run.n` and `lime/run.n`.
5. A check that installs each library alone from `git archive` of its folder into an
   empty haxelib repository and builds `ConsumerWrapSmoke` (extends
   `test/flight-app/check-haxelib-wrap.sh`).
6. Verification: `check-public-api`, `check-shared-host-compile.sh`, the 32 host
   probes, the native gate, and an integration matrix rerun that must match the
   29972c0c matrix case for case.

## Direction for host/ (user, 2026-12-18)

Parts A (native features Flight lacks) and B (generic Haxe binding plumbing) of
`host/` are offered to flight-hx; the user may work with flight-hx to adopt them.
They stay in `host/` until then and are refactored out when flight-hx ships
them. Part C, the platform model both facades share, stays as its own small
library so openfl-flight needs none of Lime's API. Inventory:
[flight-hx-host-proposal.md](flight-hx-host-proposal.md).

## Open

- **Publishing (user leaning, 2026-12-18): split.** Publish beside OpenFL and Lime as
  `openfl-flight`, `lime-flight` and `flighthost`, with a reversible switch command
  that registers them as `openfl` and `lime`. Not decided; no names change yet.
- **Publish name for the OpenFL library.** It is `openfl-flight` today, and projects
  using `<haxelib name="openfl"/>` reach it through `haxelib dev openfl`. The move
  does not rename it; the user decides when to publish.
- **Version pinning.** The three `haxelib.json` versions move together, with exact
  dependency versions once there is a first release.
