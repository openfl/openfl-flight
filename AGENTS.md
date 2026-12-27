# openfl-flight — Codebase Map

openfl-flight provides the OpenFL 9.5.2 public API with Flight (flight-hx) as the
sole implementation substrate. Application code sees OpenFL classes, methods, and
behavior unchanged; internally everything delegates to Flight's free-function API.

Read [agents/intentions.md](agents/intentions.md) for why this project exists and
what success means. Read [agents/architecture.md](agents/architecture.md) for the
adapter pattern and the three adaptation layers. Read
[agents/roadmap.md](agents/roadmap.md) for the phased implementation plan.

## Design posture

These principles are the inverse of Flight's own posture — Flight favors explicit
data and free functions; openfl-flight wraps that in OpenFL's OOP surface. Both
are deliberate.

- **OpenFL's API is the spec.** Every public class, method, field, enum, and typedef
  in OpenFL 9.5.2 exists here with the same fully-qualified name and the same
  signature. No renaming, no "improved" signatures, no new public API.

- **Flight is the implementation.** Method bodies call flight-hx. Internal state is
  Flight handles, Flight nodes, Flight geometry. Where Flight's free-function style
  and OpenFL's OOP style diverge, the wrapper bridges them — allocating return values,
  managing mutable instance state, routing event dispatch.

- **OpenFL's behavior is correct by definition.** When a question arises about what a
  method should do, the answer is whatever OpenFL 9.5.2 does. The compatibility
  harness captures that behavior as fixture data; the fixtures are the truth.

- **Flight first; OpenFL code fills the gaps.** Use Flight wherever it provides the
  behavior. Where it does not, carry the needed OpenFL 9.5.2 code into this repo,
  including `openfl._internal` code such as the AGAL converter, renderer pieces and
  platform logic, and make it work. Record each carried piece in
  `agents/flight-gaps.md` as a future migration candidate. A Flight gap is never
  a reason to leave a behavior missing, stubbed, or reported differently from
  OpenFL: implement it here, including native bindings the Flight host lacks.
  Upstream asks are optional notes for a later refactor and never block work.
  The bar is as good as or better than OpenFL 9.5.2. (User decisions,
  2026-12-02 and 2026-12-03.)

- **Scope: a full working library.** The goal is a complete, functioning
  openfl-flight in this repo that mirrors both routes OpenFL ships: the standard
  Haxe library and the npm (`openfljs`) library. Migrating carried code back into
  Flight, or replacing it with newer Flight components, is future work and not in
  scope.

- **openfl depends on lime, as stock OpenFL does (user decision, 2026-12-26).**
  This reverses the 2026-12-02 "No Lime required" rule. openfl-flight's
  haxelib declares lime (lime-flight) and flight as dependencies; lime-flight
  declares flight. The Flight host layer, which was the separate `flighthost`
  library, is sorted into lime (`lime._internal.flight`, `lime/native`,
  `lime/tools/flight`) and openfl (`openfl._internal.flight`, `openfl/native`);
  see `agents/host-sort.md`. Lime-shaped types take their real `lime.*` names
  (`lime.app.Event`, `lime.app.Future`, `lime.ui.KeyCode`), and openfl uses them
  through its lime dependency. Thin, neutral wrappers over Flight's C API are
  proposed to flight-hx as patches in `agents/flight-hx-proposals/`; whatever
  the user takes upstream is deleted from lime at the next pin. A Lime-free
  openfl (with `#if lime` / `#else` branches) is a possible later option, not a
  current requirement. The install is three dev lines: openfl, lime, flight.

- **Desktop hosts: SDL and Winit, one host layer.** Flight is meant
  to support both windowing backends. SDL with GL is the default for now, because
  Stage3D needs GL. Winit stays supported because its dependencies are lighter.
  Keep a single host layer over Flight's host APIs (in lime-flight, which
  openfl-flight uses), not two parallel implementations. The long-term
  renderer is WGPU on either backend. Where Flight
  cannot yet give a backend a capability (for example raw GL commands, gamepads
  or input on SDL), implement it here against that backend; do not build a
  second 2D renderer. (User decisions, 2026-12-02 and 2026-12-03.)

- **npm contract: openfl-js.** The npm route mirrors the `openfl` 9.5.2 package
  built by https://github.com/openfl/openfl-js. That means:
  - `lib/` CommonJS deep modules with `.d.ts`;
  - `lib-esm/` re-export modules and barrels;
  - `dist/openfl.min.js` UMD as `main`;
  - the `sideEffects` list;
  - `dist/openfl.swc`, built with `compc -keep-as3-metadata=JSModule` over `lib`.
  AS3 consumers use Apache Royale through that SWC. Acceptance tests are
  openfl-samples-as3, the generator-openfl AS3 template, unmodified
  Starling 2.8, and Flixel.

- **End goal: an OpenFL LTS that behaves like Flash.** (User decisions,
  2026-12-04.) AS3 code written for Flash, such as Starling, must
  compile and run unmodified. `openfl.*` stays the canonical namespace. `flash.*`
  is only a mapping to the same OpenFL classes: a small Royale compiler
  patch (`scripts/npm/royale/flash-aliases.patch`) resolves `flash.*` names
  through an alias map embedded in the OpenFL SWC (user decision,
  2026-12-04; an upstream Royale fix may replace it). It defines no classes of its own.
  The aliases must be true: no subclasses, one constructor, and `is`/`instanceof`
  agree in both directions. To keep the target from moving:
  - the OpenFL 9.5.2 public API and fixtures remain the baseline gate;
  - Flash is the behavioral standard (user decision, 2026-12-08). Where
    documented Flash behavior differs from 9.5.2, follow Flash, for
    example solid-fill color multipliers, nested color transform offsets,
    and blend modes compositing a container as a group;
  - each such divergence is recorded with its Flash reference in
    `agents/flight-gaps.md` and covered by a test.
  - Flash types with no OpenFL 9.5.2 counterpart (for example `Camera` or
    `ImageDecodingPolicy`) may be added under `openfl.*` as compatibility
    shims, but only when an acceptance target needs them. Each shim is listed
    in the public API allow-list as a compatibility shim and recorded in
    `agents/flight-gaps.md`. It is the one exception to "no new public API".

- **Library names emulate the libraries they replace (user decision, 2026-12-25).**
  openfl-flight's haxelib (`openfl/haxelib.json`) is named `openfl` with version
  `9.5.3`, the release it tracks, so `haxelib dev openfl <clone>/openfl` stands in
  for OpenFL and `-D openfl` version checks pass. lime-flight's is `lime` with
  version `8.4.0`, the Lime API it provides. Scripts register these directories
  under those names, never under a renamed copy.

## lime-flight (user decision, 2026-12-04)

**Retarget to Lime 8.4 (user, 2026-12-14).** The contract moves from Lime
8.3.2 to Lime 8.4. Upstream expects 8.4 final by Christmas 2026, with the API
shape settled. Lime 8.4 ships a full unit test suite, which becomes the
lime-flight behavior gate.
- **Pinned: Lime 8.4.0 (tag 2cc15bca) with OpenFL 9.5.3 (03bee7fd)** (review
  ruling, 2026-12-26). lime-flight targets Lime 8.4 only: the 8.3.2 mode, its
  snapshot, fixtures and guards are gone. The stock reference pair for every
  comparison, HaxeFlixel included, is OpenFL 9.5.3 with Lime 8.4.0.
- OpenFL 9.5.3 changes no public API from 9.5.2 (only Stage, Stage3D and
  Context3D scale handling); the OpenFL Haxe-route snapshot is captured from
  9.5.3. The npm route stays on the published `openfl` 9.5.2 package until
  openfl-js publishes 9.5.3.
- Coverage extensions and corrections to the Lime suite are prepared in
  `agents/lime-upstream.md` for the user to share upstream.

**Two entry points into Flight (user, 2026-12-14).**
- openfl-flight and lime-flight are both user-facing API layers over Flight.
  Neither requires the other, and either can be the way into Flight. They
  also work together.
- **Stock OpenFL over lime-flight** must work in the browser (HTML5), and that
  is a parity gate in this project.
- The native story for stock OpenFL over lime-flight (Cairo, HarfBuzz/FreeType,
  OpenAL, cURL) is undecided. The user is considering it, so do not expand
  native C-library dependencies for that purpose in the meantime.

**Binaries: lime owns its Flight binary (user, 2026-12-27).**
- lime-flight builds and owns its own Flight binary: Flight plus this repo's
  two Flight patches (`openfl-desktop`, `openfl-desktop-text-canvas`) and the
  native overlays, built by lime's tools (`lime/tools/flight`), one Flight per
  process. openfl-flight uses it through its lime dependency.
- The pinned flight-hx supplies the Haxe bindings only; lime passes it its
  package with `-Dflight_native`. The binary is deliberately not compatible
  with the standard Flight binary, and a build that would load a standard
  Flight binary, or bindings from a different flight-hx, stops with one error
  that says what to run.
- One code path: there are no stock-binary fallbacks or per-overlay opt-ins
  for consumers. Dev defines that keep a patch testable for upstream stay.
- The goal is a working dev build with minimal seams. No flight-hx changes are
  needed for 0.8.0. A cleaner separation (for example upstream add-on
  generation taking the overlays) is later work, for the user to decide.
- Keep the patches neutral where practical (no OpenFL names in Flight) so they
  can go upstream.

**Direction: OpenFL 9.6 + Lime 8.4 (user, 2026-12-14).**
- The goal after 9.5.2 is OpenFL 9.6. It is pre-release, so the target moves:
  track the pinned `9.6.0-dev` branch commit until a 9.6 tag or RC exists.
- OpenFL 9.5.2 public API and fixtures remain the baseline gate until 9.6 is
  tagged.
- New 9.6 public API is implemented as additive work. Most of it is Flash API
  (`openfl.xml` E4X, `SoftKeyboardEvent`, `SoftKeyboardTrigger`,
  `VsyncStateChangeAvailabilityEvent`, `SecurityPanel`).
- OpenFL's own utest suite (`tests/`) is run like Lime's:
  - tests that pass on stock are a gate for openfl-flight;
  - stock failures and Flash conflicts are recorded, with Flash staying the
    behavioral standard.
- **Flash wins over OpenFL's own tests (user, 2026-12-14).** Where an OpenFL
  test asserts 9.5.2 or 9.6 behavior that differs from documented Flash
  behavior, openfl-flight follows Flash. The test is recorded as an expected,
  documented failure with its Flash reference. A test-change proposal goes to
  `agents/openfl-upstream.md`, because upstream OpenFL is heading toward Flash
  behavior in 9.6 and later.

`lime/` in this repo (lime-flight) is the Lime 8.4.0 public API implemented on Flight,
with the same mandate as openfl-flight: match Lime's external contracts and
behavior, while the internals are wholly Flight-based. It may be forked or pruned
into its own repo once it is mature.

- **Scope: the whole Lime 8.4.0 API** (user, 2026-12-04; retargeted
  2026-12-14), measured by `test/fixtures/lime-8.4.0-public-api.json`. HaxeFlixel and other framework
  inventories don't limit scope; they mark the OpenFL↔Lime coupling points
  that must be right first.
- **Contract.** The Lime 8.4.0 public API, including the `lime` command-line
  tools (`lime build/test/run/create`, `project.xml`/HXP, templates). It is
  verified by its own public API snapshot and fixtures captured against the
  pinned Lime 8.4.0 release, with the same reference guard openfl-flight uses,
  and by Lime 8.4.0's own unit and tools test suites.
- **Vendored tools.** Carry Lime 8.4.0's tools into `lime/tools`
  (MIT, recorded in THIRD_PARTY_NOTICES). Retarget them to produce Flight
  builds (web host, SDL/Winit desktop) instead of Lime NDLL builds. Record
  each carried piece in `agents/flight-gaps.md`, as for OpenFL code.
- **Packaging.** It is its own haxelib (`lime/haxelib.json`) that
  provides the `lime` package and the defines Lime sets, so frameworks using
  `-lib lime` or `<haxelib name="lime"/>` resolve to it. Real Lime must never
  share a classpath with it; reference capture uses the real 8.4.0 release
  only, and the capture guard rejects lime-flight.
- **Coupling (user decision, 2026-12-26).** openfl-flight depends on
  lime-flight, as stock OpenFL depends on Lime; lime-flight works alone.
  - lime-flight mirrors stock Lime's `#if openfl` touch points (for example
    `lime.ui.Window` importing `openfl.display.Stage`) and adds no others
    (review ruling, 2026-12-26).
  - The Flight host and the native bindings live in lime-flight: gamepad,
    audio, cursors, dialogs, processes. Code openfl-flight alone needs stays in
    openfl; nothing is duplicated between them.
  - Input and lifecycle events reach both without either library consuming
    them.
  - `openfl.display.Window` extends `lime.ui.Window`, as in stock OpenFL.
- **Acceptance.** Pinned HaxeFlixel and other Haxe frameworks that use OpenFL
  build and run with the `lime` tools from lime-flight, comparing against
  real Lime 8.4.0 + OpenFL 9.5.3 the same way the AS3 gate does.

## Ground rules

### Language and tooling

- Haxe. Source lives under `src/openfl/`, mirroring OpenFL's package layout.
- Standard haxelib: `haxelib.json` at the root, `classPath` pointing to `src/`.
- flight-hx is a haxelib dependency.
- OpenFL 9.5.2 is a dev/test dependency only, used by the harness capture mode.
  It is never a runtime dependency of openfl-flight itself.

### Commits

- Single-line commit messages. No body. No `Co-Authored-By` trailer.
- Keep commits granular: one class or one logical change per commit.
- Stay on your working branch — do not create or switch branches.

### Implementation pattern

When implementing a class:

1. Copy the `.hx` file from OpenFL 9.5.2 `src/openfl/` into `src/openfl/` at the
   same relative path.
2. Keep every public signature exactly as-is: class name, `extends`/`implements`,
   public fields, public methods with their exact parameter names and types, enums,
   typedefs, metadata.
3. Keep `openfl._internal` code only where Flight lacks the behavior; carry it
   into this repo instead of importing it from OpenFL.
4. Replace internal state with Flight equivalents where Flight provides them.
5. Replace method bodies with calls to flight-hx where it covers the behavior.
6. Write or extend harness scenarios covering the class's public methods.
7. Run the harness in compare mode against the captured fixtures.
8. Iterate until green.

Private and `@:noCompletion` members may be changed freely — they are not part of
the public contract. Protected members (`private` in Haxe with `@:access`) should
be preserved where subclasses in the OpenFL ecosystem might rely on them; use
judgment.

### What to preserve verbatim from OpenFL source

- Package declarations
- Import lists (adjust only to add `flight.*` and to drop internals Flight replaces)
- Class/interface/enum/typedef declarations and their metadata
- Public field declarations (name, type, default value)
- Public method signatures (name, parameters, return type, metadata)
- Doc comments on public members (these are API documentation)
- Conditional compilation flags (`#if`, `@:meta`) that affect the public API

### What to replace

- Method bodies (the implementation)
- Private fields (internal state)
- `openfl._internal` code paths that Flight replaces
- Renderer-specific logic
- Platform-specific workarounds that Flight's abstractions handle

## Compatibility harness

The harness is a Haxe project with two compilation modes:

### Capture mode

Compiles against real OpenFL 9.5.2. Runs test scenarios that exercise public API
methods and captures observable results — property values, return values, exception
behavior, event dispatch sequences, callback orderings — as JSON fixture files.

Fixtures are committed to the repository and regenerated only when re-pinning to a
new OpenFL version. They are the behavioral specification.

### Compare mode

Compiles against openfl-flight. Runs the same test scenarios and asserts that results
match the fixture data.

### Scenario authoring

A scenario is a function that:
1. Sets up objects using the public API
2. Performs operations
3. Returns a structured result (property reads, return values, event logs)

Scenarios must be deterministic — no random values, no timing dependencies, no
render-dependent state. State capture only; render parity is a later phase.

Scenarios import `openfl.*` — the harness build system controls which library
provides that package. The scenario source itself is library-agnostic.

## Checkpoints

### After editing any source file

Build: verify the project compiles.

### After implementing a class

Run the harness compare mode for that package. All scenarios for the class should
be green before moving on.

### After touching the event system

Run the full events harness suite, then run display-related scenarios that exercise
event dispatch through the display list (capture/bubble propagation depends on
parent-child relationships).

### After touching geometry classes

Run geom suite, then spot-check display scenarios that use transforms — geometry
is load-bearing for display positioning.

### Before handoff

Full harness green across all implemented packages. Build clean. No uncommitted
changes to source files.

## Package map

OpenFL packages and their primary Flight counterparts:

| OpenFL package       | Flight module(s)                      | Adaptation complexity |
|----------------------|---------------------------------------|-----------------------|
| `openfl.geom`        | `flight.Geometry`                     | Low — direct mapping  |
| `openfl.events`      | `flight.Interaction`, `flight.Input`  | High — model mismatch |
| `openfl.display`     | `flight.Scene2D`, `flight.Render`     | High — structural     |
| `openfl.display3D`   | `flight.Scene3D`, 3D renderers        | High — structural     |
| `openfl.text`        | `flight.TextInput`, `flight.TextLayout` | Medium              |
| `openfl.filters`     | `flight.Bitmap`, `flight.Effects`     | Medium                |
| `openfl.media`       | `flight.Audio`                        | Medium                |
| `openfl.net`         | `flight.Net`, `flight.Loader`         | Medium                |
| `openfl.utils`       | Various, some Flight, some native     | Medium — cross-cutting|
| `openfl.errors`      | Native Haxe exceptions                | Trivial               |
| `openfl.system`      | `flight.Application` (partial)        | Low                   |
| `openfl.ui`          | `flight.Input`                        | Low                   |
| `openfl.sensors`     | `flight.Input` (partial)              | Low                   |
| `openfl.desktop`     | `flight.Application` (partial)        | Low–Medium            |
| `openfl.printing`    | Platform-specific                     | Low                   |
| `openfl.security`    | Minimal logic                         | Trivial               |
| `openfl.globalization` | Minimal logic                       | Trivial               |
| `openfl.filesystem`  | Platform-specific                     | Low                   |
| `openfl.profiler`    | Minimal logic                         | Trivial               |
| `openfl.permissions` | Minimal logic                         | Trivial               |
| `openfl.external`    | Platform-specific                     | Low                   |

Where a cell says "partial" or "various," the mapping is not yet fully characterized.
Those packages should be investigated against flight-hx's current API before
implementation begins.

## Agent roles

### Builder

Your job is to implement openfl-flight classes. For each class:

1. Read the OpenFL 9.5.2 source for the class.
2. Read the corresponding Flight module API (via flight-hx source or `agents/packages/` records).
3. Copy the OpenFL class, gut the internals, reimplement with Flight calls.
4. Author harness scenarios if they don't exist for this class yet.
5. Run the harness. Iterate until green.

You own the implementation and the scenarios. Commit each class as you complete it.
When you hit a Flight gap — something OpenFL does that Flight can't — implement the
behavior here (carry OpenFL 9.5.2 code or write the missing binding) and record it in
`agents/flight-gaps.md`. Do not leave it stubbed or blocked.

### Reviewer

Your job is to verify parity and adapter correctness.

- **API surface check:** Does the openfl-flight class have every public member that
  OpenFL 9.5.2 has? Same names, same types, same metadata? Missing or renamed members
  are defects.
- **Behavioral check:** Are the harness scenarios comprehensive enough? Do they cover
  edge cases (null inputs, empty collections, boundary values, error conditions)?
  Missing scenarios are gaps in verification.
- **Adapter correctness:** Does the Flight delegation look right? Is state kept in
  sync between the OOP wrapper and the Flight handle? Are allocations correct (OpenFL
  methods that return new objects must not return shared references)?
- **Carried code:** OpenFL internal code is allowed where Flight lacks the
  behavior. It must be recorded in `agents/flight-gaps.md`, and must not
  duplicate something Flight already provides.

### Integrator

Your job is to merge work across packages and maintain cross-package consistency.

- Run the full harness after merging. A regression in package A caused by a change in
  package B is your responsibility to catch.
- Verify that Flight dependency versions are consistent.
- Ensure the harness fixture data is current (captured from OpenFL 9.5.2).
- Track which packages are complete, in progress, or blocked on Flight gaps.

### Auditor

Your job is to independently verify parity claims.

- Run the harness from scratch against a fresh OpenFL 9.5.2 capture.
- Compare fixture data to committed fixtures — they should be identical (reproducible).
- Spot-check implemented classes against OpenFL source for signature drift.
- Verify that Flight gaps filed by builders are real (not misunderstandings of
  Flight's API).
- Report findings; do not fix them directly.

## Flight conventions that apply here

openfl-flight follows [Flight's agent conventions](https://github.com/flighthq/flight/blob/main/AGENTS.md)
with these adaptations:

- **Class structure:** Flight uses free functions and static facades. openfl-flight
  uses OOP class hierarchies (because OpenFL's API demands it). The OOP surface is
  not a deviation — it is the project's purpose.
- **Naming:** OpenFL's names win. Flight uses `createMatrix`; openfl-flight uses
  `new Matrix()`. Flight uses `get*`/`has*`/`is*` prefixes; OpenFL uses whatever
  Flash used. The public API is Flash's naming, period.
- **Source style:** Haxe conventions, not TypeScript. No `npm run fix`. Haxe
  formatting follows the existing OpenFL style (which is broadly standard Haxe).
- **Commits:** Same rule: single-line, no body, no trailers.
- **Testing:** The compatibility harness replaces unit tests as the primary
  verification. Unit tests are written only when adapter logic is complex enough
  to warrant isolated testing (e.g., event propagation internals).

## Reference material

- OpenFL 9.5.2 source: `https://github.com/openfl/openfl/tree/9.5.2`
- flight-hx source: `https://github.com/flighthq/flight-hx`
- Flight AGENTS.md (golden reference for agent behavior): `https://github.com/flighthq/flight/blob/main/AGENTS.md`
- Architecture records: [agents/](agents/index.md)
