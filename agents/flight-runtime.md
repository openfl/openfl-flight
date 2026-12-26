# Flight 0.6 runtime bring-up

## Current Flight-hx pin

The source patch gate requires Flight-hx
`29aeb0986bf9c4044cdd462db8a0236a17290427` (0.6.0) and its locked Flight producer
`db412ead93855ca480d4a5ee507643d300872d75`. The
[source register](../test/harness/vendored-sources.json) records both archive
hashes and Git trees. The generated native externs contain 26,678 HashLink
bindings and 26,740 C++ bindings, up from 5,691 and 10,394 respectively.

Prepare the checkout with `npm ci` and `npm run rehydrate`. Package the stock
externs with `npm run package:haxelib -- --externs-only`. The prior pin's
[installed-archive results](#reproduce) used the stock extern ZIP with SHA-256
`4cf9c12ff13bda2b14be64a4033962d2f3f2aeefb291153e78b84156df2b3c30`.

Build the stock Linux x86-64 development runtime with Rust 1.96.0 and the
target HashLink SDK. Fetch Cargo dependencies with the producer lock before
building offline, or pass `--allow-network` to the build command.

```sh
npm run native:build -- --profile dev --hl-include /absolute/path/to/hashlink/include
npm run gate:surface
npm run gate:web
```

The producer header documents the release pairing for owned results.
Bitmap allocation and cloning pair with `flight.Bitmap.freeBitmapRef`.
Owned text layouts pair with `flight.Textlayout.freeTextLayoutResultRef`.
Generic Texture allocation and cloning pair with `flight.Image.freeTextureRef`.
The Texture2D factory instead requires `flight_free_texture2_d_ref`, which
this pin exposes in the C header only. Keep Texture2D allocation out of the
native Haxe probe until its matching release is bound.

### Desktop host profile

Use the same profile for generation, native build, and packaging. Point
`--hl-include` to the directory containing `hl.h` from the target SDK.

```sh
npm run setup:native-tests
npm run generate -- --host-profile desktop
npm run native:build -- --profile dev --host-profile desktop --hl-include /absolute/path/to/hashlink/include
npm run package:haxelib -- --host-profile desktop
FLIGHT_HL_RUNTIME=/absolute/path/to/hl npm run gate:native-host -- hl cpp
```

The desktop build uses the `native,host-winit` Cargo features. It needs CMake
for SDL3 and the target desktop libraries. On a fresh Cargo cache, add
`--allow-network` to generation and native build to fetch locked dependencies.
The gate needs a display and a WGPU adapter. Inputs stage under `.artifacts/host-profiles/desktop`.
Install `dist/flight-0.6.0-desktop.zip` as `flight` in a separate registry
for OpenFL builds with `-D openfl_flight_native_host`.

Use a Flight version and target guard when legacy bindings are absent. Use `openfl_flight_native_host` for code that requires the wired desktop host.

Both stock comparison targets use the installed archive. When running a
standalone Linux HashLink executable from the adapter root for fixture lookup,
set `LD_LIBRARY_PATH` to the bytecode output directory so it can find the
deployed `flight.hdll`.

On Debian Linux64, the desktop build needed EGL and X11 extension development
packages, including XTEST, in addition to CMake and Wayland client development
files. The packaged smoke passes on HL and hxcpp under Xvfb with Mesa llvmpipe.
Clear inherited `WAYLAND_DISPLAY` and `WAYLAND_SOCKET` when running under
Xvfb. A stale Wayland display value made Winit select an unavailable compositor.

```sh
env -u WAYLAND_DISPLAY -u WAYLAND_SOCKET \
  FLIGHT_HL_RUNTIME=/absolute/path/to/hl \
  XDG_RUNTIME_DIR="$(mktemp -d)" \
  VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json \
  xvfb-run -a npm run gate:native-host -- hl cpp
```

The upstream gate checks window and service startup, carrier acquisition,
pumping and teardown. The Lime decision remains open until an HL and hxcpp
consumer presents a frame, receives OS input, and completes a service call.
Native Haxe gaps include WGPU frame and render-pass operations, display-graph
hit testing, input subscriptions, generic signal connect and emit, and
asynchronous filesystem and HTTP completions.

## Cross-target primitive defaults (review policy, 2026-11-16)

Preserve OpenFL 9.5.2's declared types. `Null<T>` and `Dynamic` values must retain
null across marshalling; non-nullable `Bool`/`Int`/`Float` fields and returns must
not be changed to nullable types merely to reproduce interp storage on a static
target. Reflecting a native primitive or passing it through Dynamic boxes its
existing false/zero value; it does not recover an uninitialized null. Likewise,
casting null into a native primitive does not create nullable storage.

The four initial cpp mismatches were all uninitialized, **non-nullable** OpenFL
members: AGALMiniAssembler.verbose (Bool), Event.__preventDefault returned by
isDefaultPrevented (Bool), non-Lime Window.frameRate (Float), and
LoaderInfo.parentAllowsChild (Bool). A source-faithful minimal Haxe class with
uninitialized Bool/Float fields and a Bool getter prints null/null/null on Haxe
4.3.7 interp, but false/false/0 with hxcpp 4.3.2. Both are observations of the
same declared API; neither warrants an adapter signature or initialization change.

Review approved an enumerated static-target comparison rule instead. Its evidence
bar includes an uninitialized primitive member **or** a nullable expression
crossing a non-nullable primitive return. For example, OpenFL Program3D.hx:124-132
declares `getAttributeIndex():Int` yet returns `Std.parseInt`, which yields null
for `vaX`; the static return becomes zero. This does not authorize accepting a
nondefault value or relaxing the public return type.

The source
citations and exact scenario/result paths are in
`test/harness/static-defaults.json`, outside the fixtures. Only compare mode on
cpp/hl may accept **fixture null versus that declared primitive's default** at
those paths. Other values, other paths, other scenarios, non-null fixture values,
and object-shape differences still fail. There is no wildcard, target-wide null
normalization, or fixture rewrite. Additional entries need OpenFL member/line
evidence for both declaration and null source, plus review approval. HL port work
must use the same mechanism; analogous paths are not pre-approved.

For an actually nullable API, keep `Null<T>` through locals, callbacks, collections
and return signatures until its null check; assigning it to a primitive early
can erase the distinction before a later Dynamic box. This rule also applies to
missing Dictionary values: inspect the reference generic signature and preserve
nullable semantics where the API allows them, rather than adding blanket default
equivalences to collection results.

Review also approved one Dictionary path: `utils/dictionary`,
`fixture.basicUsage.getMissing`, with `Dictionary<String, Int>.get(key):V`.
OpenFL 9.5.2 declares the generic return at
[Dictionary.hx:73](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/utils/Dictionary.hx#L73)
and forwards the backing-map result at
[line 75](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/utils/Dictionary.hx#L75).
The committed `DictionaryNullProbe` preserves this signature: interp observes
null for the missing Int, HL observes zero, and both retain null for `Null<Int>`
and String. This approval is limited to that non-nullable Int instantiation and
result path; other collection nulls are not normalized. `DictionaryBackingProbe`
confirms identical pin/HL backing classes for String, Int, object and enum keys:
`haxe.ds.StringMap`, `IntMap`, `ObjectMap` and `EnumValueMap` respectively.

Checked 2026-11-16 on Linux x86-64. Flight-hx revision:
`e2771783be94ae973295d77cd3c178b5df74ca2d`. This is a separate port toolchain;
the legacy adapter pin remains integration's responsibility.

## Runtime build

The Git checkout has declarations but no runtime binaries. Flight's supported
source-build entry point is `tools/native/build.mjs`, exposed as
`npm run native:build`. It builds the Rust `flight-ffi` crate, compiles the
HashLink adapter with a C compiler, checks the header/export/layout identity,
and writes a checksummed artifact manifest. No generated source or validation
guard was changed for this bring-up.

The pinned producer is Flight
`49c510e875461a9235b24ee846015ec1b47acd2a` plus the three patches recorded in
`patches/flight/manifest.json`. `npm run rehydrate` keeps its clean input under
`.dependencies/flight`; the build driver prepares the patched copy under
`.artifacts/flight-source-*`. Both inputs and runtime artifacts stay outside the
adapter repository.

Toolchain used:

- Haxe 4.3.7; Neko 2.4.1 for haxelib/hxcpp tooling.
- Rust and Cargo 1.96.0, matching Flight's `rust-toolchain.toml`.
- GCC/G++ 15.2.0; Node 22.23.4 and npm 10.9.9.
- Lime 8.3.2 supplies `hl.h`, HashLink 1.14.0, and `libhl.so`.
- haxelib hxcpp 4.3.2 for the plain C++ consumer. Flight's own
  `setup:native-tests` additionally downloads its pinned hxcpp source revision
  `27210f2160c1138cfde433ff2f384383928afa0d` into an isolated repository.

From the Flight-hx checkout, with Rust 1.96.0 and a C compiler on PATH:

```sh
npm ci
npm run setup:native-tests
npm run rehydrate
cargo fetch --locked --manifest-path .dependencies/flight/Cargo.toml
FLIGHT_LIME_ROOT=/home/agent/deps/haxelib/lime/8,3,2 \
  CARGO_BUILD_JOBS=2 npm run native:build -- --profile dev --allow-network
```

`FLIGHT_LIME_ROOT` is the installed Lime directory; omit it to use Flight's
default `.haxelib/lime/8,3,2`. The build defaults to release profile unless
`--profile dev` is supplied. This run staged `native/bin/Linux64/libflight_ffi.so`,
`ndll/Linux64/flight.hdll`, the native header, and
`native/artifacts/Linux64.json` with `hashLink: true`.

Observed build time was 247 seconds for the first cold FFI build, then 108
seconds for the retry and layout probe: **355 seconds total**, excluding
toolchain installation. The first attempt's layout error was actually a failed
offline `cargo run --bin flight-offsets` because `bumpalo 3.20.3` was not cached.
`cargo fetch --locked` in the prepared source followed by the same build command
resolved it. Fetching the full locked workspace before building, as upstream CI
does, avoids that missing-cache failure. The successful retry validated the
unchanged checked-in offsets.

As observed through the GitHub releases API on this date, published releases
were 0.4.0 and 0.3.0, with no 0.6.0 release ZIP. The current workflows upload
development ZIPs as CI artifacts (`flight-linux64-dev` in `ci.yml`, with other
platforms in `native.yml`). This bring-up built from source; no CI artifact was
downloaded or validated.

## HashLink smoke

Register the 0.6 checkout in a separate haxelib repository when keeping the
legacy stack installed. The following commands used this session's 0.6 dev
registration and the upstream tracked `examples/ffi-smoke/Smoke.hx`:

```sh
haxelib dev flight /home/agent/deps/flight-hx
mkdir -p /tmp/builder3-native-smoke/hl
haxe -lib flight -cp /home/agent/deps/flight-hx/examples/ffi-smoke \
  -main Smoke -dce full -hl /tmp/builder3-native-smoke/hl/smoke.hl
cp /home/agent/deps/haxelib/lime/8,3,2/templates/bin/hl/Linux64/hl \
  /home/agent/deps/haxelib/lime/8,3,2/templates/bin/hl/Linux64/libhl.so \
  /tmp/builder3-native-smoke/hl/
chmod +x /tmp/builder3-native-smoke/hl/hl
cd /tmp/builder3-native-smoke/hl
./hl smoke.hl
```

**Passed**, printing `Smoke.hx:12: FLIGHT_FFI_SMOKE_OK`. The program verifies
`lerp(0, 10, 0.25) == 2.5`, allocates a vector, checks length and field mutation,
and explicitly frees it. Flight's package macro deployed the matching shared
library and `flight.hdll` beside the bytecode; no loader-path override was used.
This proves the FFI/runtime path for those operations, not the full SDK or OpenFL
behavior. The Lime archive's `hl` is not executable until the copied file is
given executable permission.

## Secondary targets

The same native smoke passed as an ordinary hxcpp consumer:

```sh
HXCPP_COMPILE_THREADS=2 haxe -lib flight \
  -cp /home/agent/deps/flight-hx/examples/ffi-smoke \
  -main Smoke -dce full -cpp /tmp/builder3-native-smoke/cpp
/tmp/builder3-native-smoke/cpp/Smoke
```

It printed `Smoke.hx:12: FLIGHT_FFI_SMOKE_OK`. The shared Flight runtime was
deployed beside the executable, with no loader-path override. The initial hxcpp
compile/link took 22 seconds.

The real ESM installed-archive gate passed under Node:

```sh
cd /home/agent/deps/flight-hx
npm run gate:web
```

It printed `ESM installed archive: real Flight math/geometry, arrays,
callbacks/options, fields, lifecycle and tree-shaking passed`. This gate invokes
Haxe with `flight_esm` and `EsmGenerator.use()`, bundles against the clean pinned
Flight TypeScript sources with esbuild, and runs the generated bundle in Node.
It does not establish browser rendering or OpenFL fixture parity.

## Adapter port entry point

`test/harness/compare-hl.hxml` adds the requested HashLink target without changing
the existing interp, Neko, C++, or JS targets:

```sh
haxe test/harness/compare-hl.hxml
```

With per-package registration, this target starts at the seven independent
geometry scenarios. The initial unported geometry adapters fail before scenario
execution on the old Geometry facade/type calls; they no longer eagerly load
display/media/text adapters. The approved value port is now proceeding under
the version guard. HashLink is accepted by Flight's package selector; runtime
libraries alone do not implement the adapter facade/type migration. See
`agents/flight-stack.md` for subsequently verified per-scenario port results.

## Legacy boundary evidence

The literal parent of the Rust-extern replacement is
`784896110310f426bddb2066c8a649d4e50c0f64` (`78ccc15c6^`). The current adapter
cannot compile there, including with `-D flight_hx`: the fallback requires the
JavaScript runtime and the old facades are already missing.

The last legacy implementation is
`d08b491294ac3717e908db471686c5155999aefb`, immediately before the earlier
bindings restart `108af59f16de562a95cd0243325ec11aa0e71a76`. Its interp run produced
81 passes, two filesystem failures, then an uncatchable index-out-of-bounds abort
in `text/text-field-behavior`, immediately after `text/style-sheet`. Those are
the initial recovery results, not the current baseline: reviewed adapter fixes
subsequently restored **102/102** on this pin, including after scenario selection
landed. See `agents/flight-stack.md` for the current matrix.
The older `6de435ab867777a9945c7400458686ff046df9b9` cannot compile the current
adapter's newer audio/bitmap function arguments. The backward search stopped
when review selected `d08b491`.

## Adapter native handle ownership policy

This policy applies to the guarded `flight >= "0.6.0"` adapter path on HL and
C++. It is based on Flight-hx `e2771783be94ae973295d77cd3c178b5df74ca2d`, its
recorded Rust producer plus patches, and the generated FFI bodies. A generated
`Dynamic`, `hl.Bytes`, or `cpp.Star<cpp.Void>` is an opaque carrier, not a Haxe
object or permission to cast between native representations. The Haxe GC does
not automatically destroy these native allocations.

### Public value storage stays in Haxe

`Point`, `Rectangle`, `Matrix`, `Vector3D`, `ColorTransform`, `Matrix3D`, and
`PerspectiveProjection` retain their ordinary Haxe fields and OpenFL allocation
semantics. In particular, public Float fields and `Matrix3D.rawData` remain
Haxe-owned; a native `Single` field or pointer must not become their authoritative
storage. `clone()`, fresh getters, and methods returning new OpenFL values must
return independent Haxe objects. `Transform` may refer to its DisplayObject,
but its returned matrices/rectangles/color transforms are Haxe values, not
owners of the display object's native node.

Use private marshalling helpers around real Flight calls: create native input
and output values, perform the operation, copy its specified output back into
Haxe storage, then free the native allocations. Do not cache a native pointer
on a public value whose OpenFL API has no disposal contract. This preserves
Haxe-level field mutation, cloning, and aliasing without inventing a public
`dispose()` method. It does not authorize reimplementing Flight mathematics:
native Float32 precision loss is an upstream gap, not a reason to change
fixtures/tolerances or substitute local calculations.

Likewise, Haxe arrays, vectors, strings and ByteArray's managed storage retain
their Haxe owner. Pass borrowed buffer views only to verified synchronous
slice-taking calls, with correct element counts and element types. A pointer
to a boxed Rust `Vec` is not a pointer to its first element. Returning a pointer
without length, conversion and matching destruction remains BLOCKED-ON-GAP.

### Classify the FFI result, not the function's name

| Result or argument | Ownership rule at this revision |
| --- | --- |
| `createVector2`, `cloneVector2`, other verified geometry value factories | Fresh boxed value owned by the adapter call. Use the matching `freeVector2`, `freeMatrix`, `freeMatrix4`, `freeRectangle`, etc. exactly once. |
| `getNodeLocalMatrix`, `getNodeWorldMatrix`, `getNodeLocalBoundsRectangle` | The generated shim boxes a **fresh value**. These are owned snapshots despite the `get` prefix; copy out and free them. This does not make their currently unbridged node arguments safe to pass. |
| `getDisplayObjectRuntime`, `getScene2dRuntime` | The shim returns a borrowed pointer into an existing object. Never call the corresponding `free*Runtime` on this result. Keep the owning object alive; reacquire after operations that can replace/dispose its runtime. The published-ref to inner-struct bridge is currently missing, so these accessors are not yet an adapter-ready path. |
| Caller-provided `out` handle and ordinary borrowed input parameters | The call borrows them; the caller remains responsible for its allocations. An output parameter is not a new owner. Count unique allocations, not variable names, when the same handle appears more than once. |
| `createSignalScope`, `createSignalTimerState`, `createViewport`, `createNodeOrderList`, `createScene2dRuntime`, `createSpriteData` | Verified boxed allocations with matching free functions. A logical teardown, when applicable, happens before freeing the allocation. |
| `createSprite`, `createDisplayObject`, `createScene2d`; node child/parent/root results | The shim allocates a new **box containing a reference-counted handle**. Even a getter/add/remove result can allocate another box referring to the same entity. These are not raw struct addresses or borrowed child pointers. The facade lacks matching ref-handle destruction/conversion; persistent adapter use is BLOCKED-ON-GAP. |
| Unclassified handle, optional pointer, string, collection or callback result | Inspect the specific Rust signature **and emitted shim** before use. A non-null return or successful typecheck does not establish ownership. Missing release, length or lifetime information is a Flight gap. |

The relevant producer distinction is explicit: `BoxReturn`/`OptionBoxReturn`
allocate with `Box::into_raw`; `RefReturn` returns an existing address;
`ArcRefReturn`/`OptionArcRefReturn` allocate a box around the returned `Arc`.
Native geometry `free*` functions drop `Box::from_raw`. Reference-counted payload
sharing does not eliminate the separate ownership of each returned box.

### Release points and aliases

- Release every owned temporary on normal return **and** on a Haxe exception.
  Clean up earlier allocations if a later allocation or operation fails. Copy
  public results out before cleanup, and never retain a freed pointer in a
  wrapper, pending callback or returned value.
- Use distinct input/output allocations unless the emitted native entry point
  explicitly handles aliasing safely. The native shim can construct simultaneous `&mut` and `&`
  Rust references; merely passing the same pointer as `out` and input can violate
  Rust aliasing even if the arithmetic would otherwise work in-place. Copy an
  OpenFL `matrix.concat(matrix)` or similar self-alias into separate temporaries.
- For ordinary transient geometry, use `free*`, **not** pool `release*`, and do
  not call both. At this revision `releaseVector2` reads/moves a value from the
  pointer into the SDK pool via `std::ptr::read`; it does not free the allocation.
  Rust considers that value consumed. Treat it as invalid afterward; do not
  follow it with `freeVector2` or reuse it. Generic consuming parameters require
  a separately verified transfer/destruction contract before adapter use.
- Logical teardown and deallocation are distinct. A genuinely owned signal
  scope is disconnected before `freeSignalScope`; an owned node order list is
  disposed before `freeNodeOrderList`. `disposeNode` accepts a shared reference
  and does **not** destroy the FFI reference box. Removing a display child must
  not destroy an object still held by application code.
- Borrowed results are never freed or transferred, including through an alias.
  A callback's borrowed payload may be copied into a Haxe event/value during
  dispatch; retaining it asynchronously requires an explicit native retain or
  clone contract. Callback functions/context must remain rooted until native
  disconnection/cancellation guarantees no further invocation.

Persistent resources need one recorded adapter owner, a matching native
destructor, and a verified disposal/finalization path. An OpenFL class with an
explicit disposal API releases its owned resources there; shared/borrowed
resources must outlive all users. For classes without that API, establish a
tested internal lifetime bridge before retaining a native allocation. GC of a
raw pointer, dropping a Haxe field, or guessing that a scene owns every returned
handle is not that bridge. The present ref-box/type-conversion gaps block this
for published nodes/scenes; they must be closed upstream rather than leaked or
freed through an unrelated helper.

On JS, synthetic native `free*` helpers are no-ops because JS objects are
GC-managed, while SDK `release*` operations still have pool semantics. Keep
native cleanup behind the verified version/target path; do not use this
distinction to share pooled results between public OpenFL values.

## Step 3 binding readiness (2026-11-16)

This scope uses the same Flight-hx `e2771783be94ae973295d77cd3c178b5df74ca2d`
and the staged, ABI-checked Linux64 runtime. The HL function modules contain
14 Signals, 110 Node, and 54 Scene2D declarations. Counts establish emitted
surface, not that those functions compose into a usable scene or callback ABI.

| Area | Real bindings today | Adapter readiness |
| --- | --- | --- |
| Signals lifecycle | Scope/timer-state creation and frees, scope disconnect; existing connection pause/resume/disconnect/query; timer functions with raw callback/context carriers | Empty scope/timer-state lifecycle executes on HL. Generic signal creation, listener registration, emit/cancel and generic payload types are absent from the generated facade, although implemented generically in Rust. Connection controls alone cannot subscribe. **BLOCKED-ON-GAP** for Stage/Window/text/service signal bridges. |
| Node passive helpers | Viewport create/fields/aspect/free; order-list create/clear/dispose/free; scalar fit/fill helpers | These execute on HL with independently owned boxed values. Useful primitives, but they do not create a display tree or translate host events. |
| Node hierarchy | Add/remove/reparent, child/parent/root/index/contains queries, ordering, invalidation/revision functions | Actual native functions exist. Their arguments expect specific Rust reference carriers that do not match the concrete Scene2D factory results by a Haxe cast. Returned references allocate boxes without matching destruction. **BLOCKED-ON-GAP** for DisplayObjectContainer/Tile hierarchy until the handle ABI is fixed. |
| Node transforms/bounds | `getNodeLocalMatrix`, `getNodeWorldMatrix`, `setNodeLocalMatrix`, `getNodeTransform2d(out, node)`, `setNodeTransform2d`, bounds getters/ensure and width/height setters | The algorithms are bound; it is inaccurate to call the entire transform surface absent. Matrix/bounds getters allocate owned snapshots. `Transform2D` construction, fields and free also exist in Geometry. Use after the node carrier is valid. Missing old local/global conversion names can then be adapted by composing Flight's world-matrix and Geometry point-transform functions, subject to exact numeric parity. **BLOCKED-ON-GAP** now on node carriers/lifetime, not on reimplementing the transform algorithm. |
| Appearance/color | Appearance trait fields and initializer declarations, enabled setter, tint-only adjustment setter | No valid projection from a published node reference to those raw trait struct fields; opaque initializer options do not supply a full authored configuration path. Tint does not represent OpenFL's full color transform/adjustment stack. **BLOCKED-ON-GAP** for DisplayObject appearance/color and filter coupling. |
| Scene2D allocation/size | `createScene2d`, `createSprite`, `createDisplayObject`, `setScene2dSize`; typed runtime/data factories and frees | Runtime/data factory lifecycles execute on HL. Published entity factories return boxed `Ref` handles, not the raw structs expected by several generated fields/accessors. No matching ref-box destruction is exposed. **BLOCKED-ON-GAP** for retaining a Stage/Sprite or accessing its fields safely. |
| Scene membership/root | `getScene2dRoot(node)` and runtime/signal queries | The producer takes `Node2DRef` and returns the **Scene2D containing that node**, not the display root of a Scene2D. Do not replace `scene.root` with this function. A supported scene-to-display-root getter, consistent reference access, and configuration for color/alignment/scale mode remain needed. |
| Application/host ingress | No replacement `Application`, hostLime window/bootstrap or Interaction facade in the exposed set | A headless owned-value probe is possible; constructing a working Stage/application or receiving native events remains **BLOCKED-ON-GAP**. Do not install a substitute adapter scene, signal implementation, or host backend. |

The ordinary OpenFL `EventDispatcher` already implements its listener iteration
in Haxe; preserve its propagation/cancellation behavior. That does not supply
Flight host ingress. Its DisplayObject dependency also means that merely
selecting an events package does not remove the scene prerequisites.

### Executed subset and limits

`test/harness/probes/Step3Bindings.hx` is a standalone Flight probe. It checks
owned scope/timer-state cleanup, viewport mutation/aspect, empty order-list
cleanup, scalar fit/fill, and owned Scene2D runtime/SpriteData cleanup:

```sh
haxe -lib flight -cp test/harness/probes -main Step3Bindings \
  -hl /tmp/flight-step3/probe.hl
cp /home/agent/deps/haxelib/lime/8,3,2/templates/bin/hl/Linux64/hl \
  /home/agent/deps/haxelib/lime/8,3,2/templates/bin/hl/Linux64/libhl.so /tmp/flight-step3/
chmod +x /tmp/flight-step3/hl
/tmp/flight-step3/hl /tmp/flight-step3/probe.hl
HXCPP_COMPILE_THREADS=2 haxe -lib flight -cp test/harness/probes \
  -main Step3Bindings -cpp /tmp/flight-step3-cpp
/tmp/flight-step3-cpp/Step3Bindings
```

All three probe groups passed on HL 1.14.0 and C++/hxcpp 4.3.2. No published scene/node reference,
listener callback, parent/child mutation, borrowed runtime getter or appearance
projection was exercised. Passing these passive helpers is not evidence that
the blocked Step 3 adapters can be ported today. The
[native handle ABI ask](flight-gaps.md#native-reference-handles-and-destruction)
and the existing Signals, Node property/color, and Application asks gate that work.

Producer evidence for the scope: `flight-ffi/build.rs` and its generated
`ffi_generated.rs` distinguish boxed values, borrowed addresses and boxed `Arc`
references; `flight-node/src/types.rs` defines `NodeRef = Ref<dyn Node>`;
`flight-scene2d/src/sprite.rs` returns `Ref<Sprite>`;
`flight-scene2d/src/scene2d.rs` distinguishes scene creation, membership lookup,
raw runtime borrows and reference-taking size mutation. These are different
native representations even when Haxe declarations call all of them `Dynamic`.

## Independent integration reproduction (2026-11-16)

Integration independently built Flight-hx
`e2771783be94ae973295d77cd3c178b5df74ca2d` from source, without the transferred
runtime tar. The documented npm/setup/rehydrate/locked-fetch/build sequence
succeeded unchanged, with Rust/Cargo 1.96.0, Haxe 4.3.7, Neko 2.4.1,
GCC/G++ 15.2.0, Node 22.23.4, npm 10.9.9, Lime 8.3.2 and hxcpp 4.3.2.
The cold build took **352 seconds**: FFI compilation reported 3m58s, followed by
layout/artifact validation. Fetching the clean locked producer workspace before
building avoided the earlier offline-cache failure; no retry was needed.

Actual checkout: `/home/agent/flight-hx`. Its installed Lime root was
`/home/agent/flight-hx/.haxelib/lime/8,3,2`, supplied as FLIGHT_LIME_ROOT.
The ignored manifest has `hashLink: true`, three staged files and extern
provenance SHA-256
`1969a2aff87d09afe595ec07c66cbe2ee658aafc857299d3f2de0d7c97b215f6`.
The dependency Git tree remained clean: no generated bindings or validation
checks were modified. No binaries enter the adapter repository.

### Clarification: local haxelib registry precedence

A repository-local `.haxelib` can override the global registration and
HAXELIB_PATH. Merely changing a global `haxelib dev` is insufficient when the
adapter compile runs under its local legacy registry. Verify `haxelib config`
and `haxelib path flight` **from the actual compile directory**: the native
compile must report `flight=0.6.0`, and the pinned compile `flight=0.4.0`.

Integration preserved the adapter's local pin, registered 0.6 and hxcpp in the
external registry, and compiled from `/tmp` using absolute classpaths. For this
layout, from the adapter repository root:

```bash
ADAPTER_ROOT="$PWD"
FLIGHT_ROOT=/home/agent/flight-hx
HXCPP_ROOT="$(haxelib libpath hxcpp)"
NATIVE_OUTPUT=/tmp/flight-native-geom
(cd /tmp && haxelib dev flight "$FLIGHT_ROOT")
(cd /tmp && haxelib dev hxcpp "$HXCPP_ROOT")
(cd /tmp && haxelib path flight)
haxelib path flight
mkdir -p "$NATIVE_OUTPUT/hl" "$NATIVE_OUTPUT/cpp"
common=(-cp "$ADAPTER_ROOT/src" -cp "$ADAPTER_ROOT/test/harness/src"
  -lib flight -D tools -D desktop -D openfl -D harness_compare
  -D harness_scenario=geom/point,geom/rectangle,geom/matrix,geom/vector3d
  -main harness.Main)
(cd /tmp && haxe "${common[@]}" -hl "$NATIVE_OUTPUT/hl/geom.hl")
(cd /tmp && HXCPP_COMPILE_THREADS=2 haxe "${common[@]}" -cpp "$NATIVE_OUTPUT/cpp")
cp "$FLIGHT_ROOT/.haxelib/lime/8,3,2/templates/bin/hl/Linux64/hl"   "$FLIGHT_ROOT/.haxelib/lime/8,3,2/templates/bin/hl/Linux64/libhl.so" "$NATIVE_OUTPUT/hl/"
chmod +x "$NATIVE_OUTPUT/hl/hl"
# Execute from the adapter root so fixture and policy JSON paths resolve.
"$NATIVE_OUTPUT/hl/hl" "$NATIVE_OUTPUT/hl/geom.hl"
"$NATIVE_OUTPUT/cpp/Main"
haxe test/harness/compare.hxml
```

Independent executions returned **HL 4/4**, **C++ 4/4**, and pinned legacy
**102/102**. No loader-path override was needed; Flight deployed its matching
shared library/adapter next to the outputs. These counts certify the four
selected existing fixtures, not all seven geometry cases, Float64 parity, the
full native harness, scene handles or listener bindings. ColorTransform,
Matrix3D/Utils3D and the other filed capability/ABI gaps remain blocked.

## Step 4 binding readiness (2026-11-16)

Scope: the same ABI-checked Flight-hx
`e2771783be94ae973295d77cd3c178b5df74ca2d` native stage, Haxe 4.3.7. Standalone
checks isolate CPU/value capabilities; they do not port BitmapData/Texture/Font
or execute their OpenFL fixtures.

| Area | Real capability exercised / found | Remaining adapter blocker |
| --- | --- | --- |
| CPU Bitmap scalar pixels | Owned create/free; packed RGBA get/set, RGB mutation preserving alpha; clone with independent pixels; invalidation | This subset is real and usable with known dimensions. No claim of a full BitmapData port. Public native metadata for width/height/version/alpha/pixel order remains missing; `.width`, `.height`, `.data`, `.version`, `.alphaType` fail the compile probe. |
| Bitmap bulk/region operations | Extract/write, copy, threshold and many other CPU operations have bindings, often with caller buffer lengths | **BLOCKED-ON-GAP:** region construction consumes the Bitmap through a shim without a complete transfer/free contract. A raw pointer cast or retaining both owners is invalid. See the new [region ownership ask](flight-gaps.md#native-bitmapregion-consuming-ownership-contract); no region operation was executed. |
| Bitmap color/readback | ColorScaleBias type and color operations are declared | **BLOCKED-ON-GAP:** native ColorScaleBias has no exposed scale/bias fields or usable configuration factory; host readback/encode capabilities and metadata still need their documented bridge. No default color adjustment or fabricated pointer was substituted. |
| Sampler values | Owned factory/clone/equality/free; writable anisotropy; pixel-art factory disables mipmaps; clone independence | Sampler values work. Authored min/mag/wrap configuration and attaching a sampler to a texture require supported options/accessors; the probe does not attach one or certify Bitmap smoothing. |
| Generic empty Texture | `createTexture(null)` uses the producer's explicit optional-options path; clone/free, source-presence/readiness and unbound size queries, UV scale/transform/reset and independent clone state work | **BLOCKED-ON-GAP** for authored sources/options and upload. Native CreateTextureOptions is opaque. An empty/default-only probe is not permission to discard authored options in the adapter. Unbound size is **-1** in this Flight API, not an inferred OpenFL default. |
| Texture2D | Owned zero-argument allocation/free works | No supported implicit conversion to the generic Texture carrier; the negative probe rejects assigning one to the other. Do not cast a Texture2D struct to the distinct Texture enum. Source/sampler attachment, video and cube-face operations still need bindings. |
| FontResource | Owned allocation/free works for the default unloaded resource | **BLOCKED-ON-GAP** for family/face configuration, loading and embedded registration. Native family assignment fails the probe. Keeping only Haxe font metadata while giving Flight an unnamed resource would not preserve font selection. |

### Standalone checks

The checked-in [Step4Bindings](../test/harness/probes/Step4Bindings.hx) uses no
OpenFL adapter and never creates a consuming BitmapRegion, reinterprets a
Texture2D, or assigns a fabricated native options object. Four runtime groups
exercise scalar pixels/clone ownership, standalone samplers, empty textures/UV,
and unloaded font allocation. Inputs use exactly representable values; this
does not resolve the separate Float32 precision gap.

**All four runtime groups pass on HL 1.14.0 and C++/hxcpp 4.3.2.** These are
Flight-only probe results, not four passing OpenFL fixture scenarios.

```sh
haxe -lib flight -cp test/harness/probes -main Step4Bindings \
  -hl /tmp/flight-step4/probe.hl
# Copy/chmod the matching Lime HL executable/libhl.so as in Step 3, then:
/tmp/flight-step4/hl /tmp/flight-step4/probe.hl
HXCPP_COMPILE_THREADS=2 haxe -lib flight -cp test/harness/probes \
  -main Step4Bindings -dce full -cpp /tmp/flight-step4-cpp
/tmp/flight-step4-cpp/Step4Bindings
```

[Step4MissingFields](../test/harness/probes/Step4MissingFields.hx) contains five
compile-only negative probes. Select one define: `probe_bitmap_metadata`,
`probe_texture_options`, `probe_texture_projection`, `probe_font_family`, or
`probe_color_scale_bias`. Each rejects the missing field/configuration or carrier
conversion on **both HL and C++**. None of those accesses is executed:

```sh
haxe -lib flight -cp test/harness/probes -main Step4MissingFields \
  -D probe_font_family -hl /tmp/font-fields.hl --no-output
```

The missing family/metadata fields and incompatible option/type assignments are
binding gaps, not observed rendering or fixture regressions. Step 4's next port
can use the verified primitives, but region ownership, metadata, texture source/
options and font registration stay BLOCKED-ON-GAP. The
[prioritized maintainer list](flight-0.6-asks.md) deduplicates these with the
earlier handle, buffer, render and text asks rather than requesting parallel APIs.

Integration independently repeated all four Step 4 runtime groups on HL and C++
using its source-built runtime, plus all five negative compile checks on each
backend. The failures were checked to be the intended missing field/options or
Texture2D-to-Texture conversion diagnostics, not setup failures. Pinned interp
remains 102/102; the standalone probe evidence does not unblock full Step 4.

## Executing the adapter harness on JS ESM (2026-11-16)

The existing point, rectangle, matrix and vector3d fixture scenarios execute
under Node and pass **4/4** with Flight-hx
`e2771783be94ae973295d77cd3c178b5df74ca2d`. The real TypeScript source is its
locked Flight revision `49c510e875461a9235b24ee846015ec1b47acd2a`.
The same adapters and version guards used on HL/C++ pass unchanged. No fixture,
scenario body, adapter signature, numeric tolerance or comparison-policy entry
was changed. JS does not enable cpp/hl's reviewed null-default equivalences.
The legacy `d08b491294ac3717e908db471686c5155999aefb` interp suite remains
**102/102** after the harness plumbing changes.

### Reproduce

Use Haxe **4.3.7** on PATH and Node **22** (tested 22.23.4, npm 10.9.9).
Prepare a separate clean Flight-hx checkout at the [current exact pin](#current-flight-hx-pin):

```sh
cd /absolute/path/to/flight-hx
git rev-parse HEAD
npm ci
npm run rehydrate

cd /absolute/path/to/openfl-flight
node test/harness/run-js-esm.mjs --flight-root /absolute/path/to/flight-hx
```

Preparation installs Flight-hx's locked esbuild dependency and rehydrates the
locked TypeScript producer checkout. Neither Cargo nor the native runtime stage
is required for this target. The runner rejects a dirty/wrong Flight-hx checkout
or a different Haxe version; Flight's own bundler also rejects dirty/wrong
TypeScript source. `FLIGHT_HX_ROOT` may replace `--flight-root` and
`HAXE_COMMAND` may name the Haxe 4.3.7 executable.

The checked-in `compare-js-esm.hxml` supplies `flight_esm`, full DCE and
`--macro EsmGenerator.use()`, with those same four scenario selectors. The
runner calls Flight's official `tools/package-haxelib.mjs --externs-only`,
extracts that consumer ZIP using its archive reader, and expands the HXML with
absolute installed classpaths and the ZIP's package macro. Compilation runs from
a temporary neutral directory: a repository-local `.haxelib` cannot select the
legacy Flight library. This does not alter either haxelib registry. A dev
classpath alone is not the package-under-test.

Flight's official `bundleFlightJs` then bundles the consumer with
`platform: 'node'`, resolving `@flighthq/*` to the real locked `.ts` files.
Missing exports/warnings are fatal; the runner also checks the esbuild metafile
includes real geometry sources. It executes the bundle from the adapter root
so existing fixture paths resolve normally, forwards the process exit code,
and rejects an empty run. No browser, mock Flight modules, WASM or C ABI runtime
is used for this test.

Default artifacts live under ignored `build/test/harness-esm/`: the extern ZIP,
unique extracted installed package, `consumer.mjs`, `bundle.mjs`,
`compile.log`, `run.log`, `metafile.json` and `result.json`. The report records
both locked revisions, ZIP hash, exact compiler arguments, installed path,
Haxe/Node versions, executed scenario names, pass/fail counts and exit code.
The observed extern ZIP SHA-256 at the November 16 checkpoint was
`6dbe193d1dbca7aade0791ee273b58c86d62e3b502b8899101e397dc155e884d`.
`--out-dir`, `--package` and `--scenario` support incremental runs; an unknown
scenario was checked to fail before execution with the intended registry
diagnostic. The nine registration plumbing tests also pass.

### Harness Node host limitation

The first build using installed hxnodejs 12.2.0 failed because its EventEmitter
uses `@:jsRequire(module, member)`. Flight's scoped ESM generator explicitly
rejects member-form imports and requests a whole-module binding. Harness
`Host.hx` therefore binds the whole `node:fs` and `node:process` modules for
fixture text I/O and reporting under `harness_node_esm`; native/interp builds
still delegate to `sys.FileSystem`, `sys.io.File` and `Sys`. This is test-runner
plumbing, not an OpenFL filesystem backend or a JS adapter workaround. The old
`compare-js.hxml` remains unchanged and compile-only. A browser fixture runner
would need its own fetch/embedded-fixture host rather than Node's filesystem.

### HTML5 conformance build scope

The legacy Flight `d08b491` route uses the standard Lime 8.3.2 HTML5
build. The [display smoke](../test/display-smoke/README.md) checks Graphics
and Bitmap pixels, Stage background, and browser mouse dispatch.

The stock Flight 0.6 HTML5 route uses the [Lime-free app build](#lime-free-applications-and-integration-gate).
The library, app, fixture, and npm builds select the web host through the same
compiler macro. Combining the Lime application build with Flight 0.6 ESM
reports a configuration error. The legacy Lime smoke uses Flight `d08b491`.

The browser fixture gate uses the installed stock extern archive independently
of Lime's display bootstrap. Run with Node 22, Haxe 4.3.7 and Chromium:

```sh
node test/harness/run-js-esm.mjs --flight-root /path/to/flight-hx --browser /path/to/chromium
```

The runner embeds the checked-in fixture JSON in a local test page and records
the actual browser comparison status in the result JSON. It supports the same
package and scenario selectors as the Node gate.

## Lime-free applications and integration gate

Use Haxe 4.3.7, Node 22 and the [pinned Flight packages](#current-flight-hx-pin).
Extract the extern-only package for web and the desktop package for native.
Set `FLIGHT_HX_ROOT` to the prepared Flight-hx checkout. Install hxcpp in the
Haxe registry used for C++ builds. The app compiler uses the extracted package
directly and runs outside the project registry.

From this repository, build and serve the browser sample:

```sh
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app \
  BrowserFlightSmoke build/my-app/web test/flight-app/assets
python3 -m http.server 8765 --bind 127.0.0.1 --directory build/my-app/web
```

Pass your source directory and a class with `static main()` to build your app.
The browser build emits `index.html`, a bundled `app.mjs`, and its Flight
metafile. The optional assets directory is copied to `assets/` for relative URL
loads. The sample loads an asset through the Flight web HTTP host, uses
OpenFL geometry, and reads back real WebGL pixels. It exercises a Flight shape
and bitmap-backed sprite, composition between the background and 2D scene,
and resizing the browser drawing buffer. The runner sends a real browser
mouse press and checks the Flight web input signal and canvas-relative location.

Use the Flight desktop package to compile the native host probe:

```sh
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src \
  NativeDisplayFrameSmoke build/my-app/hl
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src \
  NativeDisplayFrameSmoke build/my-app/cpp
```

Flight deploys its native libraries alongside `app.hl` or the hxcpp executable.
On Linux, expose the HL output directory through `LD_LIBRARY_PATH`. The shared
desktop host defaults to SDL with GL. The Haxe define `openfl_flight_winit`
selects Winit with WGPU as the default, and a caller can select a backend
explicitly when constructing the host. Both use the same service loop and
submit an existing Flight scene. The native frame sample selects Winit and
verifies a presented frame and OS mouse input. The SDL probe verifies GL frame
composition through the same host. See [desktop host capability parity](flight-asks-native.md#desktop-host-capability-parity)
for SDL mouse and keyboard access and the remaining renderer capabilities.

`PublicDesktopStageProbe` starts a Lime-free `Application` and uses a real
`NativeWindow`, `Stage`, `Sprite`, `Bitmap`, `Tilemap`, and `TextField` on
the pinned Flight desktop package. The required gate checks event order,
resized pixels, mixed Graphics fills, text glyphs, and an X11 click on both
SDL and Winit with HashLink and hxcpp. On SDL it also creates a public
`Context3D` and samples the composited Stage3D layer.

On Linux, run the required Lime-free integration gate with
`test/flight-app/gate.sh`. Register the libraries as the README's Get started
section does; the gate takes flight from that registration. Set
`OPENFL_NPM_REFERENCE` to the extracted openfl@9.5.2 npm package and
`OPENFL_REFERENCE` to the stock OpenFL 9.5.2 haxelib directory, which
`check-stock-openfl-tools.sh` builds through lime-flight's tools in the browser
(through `lime test html5`'s own server), on HashLink and on hxcpp. The gate runs Chromium, native HL and hxcpp display/input
checks, and the npm build and smoke. Set `CHROMIUM` or `FLIGHT_HL_RUNTIME` to
override either executable. Use Xvfb, xdotool, ImageMagick and a Vulkan driver
as in the [native probe recipe](../test/display-smoke/README.md#native-winit-frame-probe).
The Lime application templates and sample conformance runs are optional
compatibility smoke tests.
