# Flight upstream requests

Requirements on flight-hx discovered during openfl-flight implementation. Each entry
describes what openfl-flight needs, why, and what the current workaround is (if any).

Status key: **open** — needed, not yet filed or addressed; **workaround** — openfl-flight
has adapter code that could be removed if Flight provides this; **filed** — communicated
upstream; **resolved** — available in flight-hx.

---

## Structured native window creation diagnostics

Could the SDL and Winit creation APIs expose the failed stage and the
platform message separately through their native bindings? The SDL host
already preserves both when it produces its diagnostic. Lime 8.4 needs
to report the platform message to the user after a failed first window
and allow applications to retry. Separate fields would let adapters
reuse the message without parsing the formatted SDL explanation, and
give the Winit route equivalent diagnostic information.

## Desktop window operations SDL 3 and X11 have but Flight's host does not expose

**landed** at Flight 4c413c7d (section T, `DesktopWindow` on both hosts; verified upstream on Linux X11 only). The
overlay now calls Flight for stacking (`stack_window`), interactive move and resize (`begin_window_drag`), keyboard
grab, pointer confinement (`set_pointer_rectangle`), native handles, system theme, display scale (now on Winit too),
pixel cursors (now on Winit too) and fullscreen readback, and its own X11 restack, lower and move/resize code is
deleted. Still carried, as Flight has no equivalent:

- **Decoration appearance:** X11's `_GTK_THEME_VARIANT` hint, set and read back as Lime 8.4 does
  (`openfl_desktop_window_set_appearance`, query 3). Flight reads the system theme but sets no per-window variant.
- **Cursor area on a hidden window:** `set_pointer_rectangle` grabs the pointer at once on X11, which a window
  that is not viewable cannot take, so it refuses. SDL 2 kept the area and applied it when it could, and Lime 8.4's
  `ui.WindowTest.testMouseRectKeepsTheCursorWhereItIsSet` sets it on a hidden window. The overlay keeps such an
  area and applies it at the first per-frame poll that finds the window viewable. Ask: keep a refused area and
  apply it on map, as SDL does.
- **Exclusive fullscreen kind:** whether an SDL window's fullscreen has a display mode of its own (query 5's SDL 2
  flag), read with `SDL_GetWindowFullscreenMode`. `desktop_fullscreen` says only whether it is fullscreen.
- **Synchronous fullscreen:** after a fullscreen change on an SDL window, `SDL_SyncWindow`, so the window reads
  back its new state at once. SDL 3 applies it asynchronously on X11, where SDL 2 did not.
- **Keyboard grab on an unfocused Winit window:** Flight's Winit host grabs the X11 keyboard at once
  (`grab_x11_keyboard`), which X refuses for a window without the focus, so it reports false. SDL 3 keeps the request
  and takes the keys when the window gains the focus (`SDL_SetWindowKeyboardGrab`), and Lime 8.4's
  `ui.WindowTest.testKeyboardGrabIsKeptUntilReleased` asks on an unfocused window. lime-flight's `Window` keeps such a
  request and asks again on focus-in. Ask: keep a refused grab and apply it on focus, as SDL does.
- **Brief frame flash on Winit:** Flight's Winit attention capability leaves `flash_window_frame` empty, and
  `flashWindowFrame` throws on an empty slot; thrown across the FFI, that aborts the process (Lime 8.4's
  `ui.WindowTest.testFlashing`). The host layer flashes briefly on Winit as SDL 3 does on X11 (`X11_FlashWindow`): the
  attention request, only on an unfocused window, cleared a second later. Ask: fill the slot on Winit (winit's
  `UserAttentionType::Informational`), or a way to ask whether an optional slot is filled before calling it.
- **New window position on Winit:** a Winit window goes where the window manager puts it (0,0 with none), where
  Flight's SDL host centers it as SDL 3 does. lime-flight centers each coordinate not given itself. Ask: center a new
  Winit window on its display by default, so both hosts open windows in the same place.

## Per-draw immediate data for custom draws

**API landed at 29972c0c (4ee1e6188); unusable until a desktop host requests `wgpu::Features::IMMEDIATES`** (see B-10 below). Original ask: A custom draw can change per-draw values only by binding a different bind group
or dynamic offset per draw. Flight's custom pipelines are created with
`immediate_size: 0`, so a caller has no push-constant or immediate path. The Haxe-only
Stage3D lane (`-D openfl_flight_stage3d_wgpu_stock`) gives each draw its own vertex and
fragment constants and so rebinds one dynamic-offset bind group per draw.

At 1000 varying draws that rebind costs about 21 µs each, a 45 ms frame. This was measured
on lavapipe, the software Vulkan driver in this environment and its only GPU; hardware
drivers normally make the rebind cheap, so the size is not representative
([measurements](flight-stage3d-stock.md#where-the-1000-draw-frame-goes-review-880a79ed)).

The ask: let a custom pipeline descriptor declare an immediate range, and add a recorder
command that sets immediate bytes for the following draws, from Rust, TS and C. A caller
could then pass small per-draw data without touching bind groups.

## Bulk command recording for custom draws

**open.** Each recorded custom-draw command is one C call that Flight checks against the
draw's bound state. That check is correct and wanted. At about 270 ns per command it adds
1.6 to 5 ms of CPU per frame at 1000 Stage3D draws; the HashLink call itself costs 4 to
5 ns. The cost is Flight's validation, not the call boundary
([measurements](flight-stage3d-stock.md#where-the-1000-draw-frame-goes-review-880a79ed)).

The ask: a call that records N indexed draws from caller arrays in one call, checked once
per batch where the bound state does not change between draws. Per draw it would take the
index range, base vertex, first instance and dynamic offsets. A caller could then submit a
frame's draws with one crossing. This saves CPU only; it does not change the GPU cost
above.

## Scale9 mapper from values, and texture size from C

**answered at 29972c0c** (value mapper 272497596, flat command buffers 5dd82d689; see B-10 below). The desktop remap stays in Rust as the fastest path, so the texture size getter is no longer needed here. Original ask: `flight_create_shape_scale9_mapper` takes its x and y axis functions as C callbacks.
A HashLink or other managed caller cannot pass a closure as a C function pointer, so it cannot use
Flight's scale9 geometry mapping without native glue. The ask is a mapper built from values (the
grid rectangle, the target bounds and the axis scales, using the standard nine-slice rule), from
Rust, TS and C.

Separately, C has no getter for a `Texture`'s source size (width and height), which a caller
needs to rescale a bitmap paint.

Also needed, for cost rather than capability: read and write a whole shape command list as
one flat buffer (tags plus a packed number area) instead of one C call per token. The Haxe scale9
paint remap spends most of its 273–283 µs per 40-command shape on per-token reads, the rebuilt
token list and its re-clone, against 55–57 µs for the same rule in Rust. A tweened scale9 object
remaps every frame, so 100 of them cost about 28 ms per frame in Haxe against 5.6 ms in Rust.

Workaround: two helpers in `lime/native/flight/desktop-graphics`
([triage](flight-adapter-triage.md#scale9-desktop-paint-remap-moved-to-haxe-review-b8b6c57d-step-2)).

## Text measure provider callable from native Haxe, and per-glyph access on a shaped run

**open.** OpenFL's desktop layout rounds each glyph advance to whole pixels and adds tracking
after (`round_desktop_text_advances` in `lime/native/flight/desktop-text`). Moving that rule into Haxe needs
two things the 97fe0b0f C surface lacks:
1. `flight_create_text_measure_function` takes a C function pointer. flight-hx bridges some
   callbacks to native Haxe (the SDL mixer processors, 43ec5b34) but not this one, so a HashLink
   caller cannot install a measure provider without native glue.
2. A `ShapedRun` exposes its glyph count and total advance from C, but no getter or setter for
   glyph *i*. Per-glyph `ShapedGlyph` getters exist with no way to reach a run's glyphs, so a
   caller cannot round individual advances.

The ask: bridge the measure-function callback for native Haxe the way the mixer processors are,
and add indexed glyph access on a shaped run (get and set `x_advance` / `y_advance` of glyph *i*),
from Rust, TS and C. Until then the 13-line Rust rule stays in `lime/native/flight/desktop-text`. The
measured effect of not rounding is in
[the triage](flight-adapter-triage.md#measurements-review-880a79ed): every textWidth changes,
by up to 6.63 px.

## flight-hx: typed facades identical across hl and cpp, and HL/C-callable prim names

**open.** Two packaging asks for flight-hx, found while running the Haxe-only lanes on every
native Haxe target
([triage](flight-adapter-triage.md#per-pixel-haxe-on-hxcpp-and-hashlinkc-review-6a552b0d)):
1. **Typed facades identical across HashLink and hxcpp.** The caller WGPU resources (buffers,
   textures, views, samplers, bind groups, shader modules, pipeline descriptors), render pass
   begin and end, custom draw begin, end and commands, and shape command tokens are generated
   only as raw externs (`flight._hl.raw.*`, `flight._cpp.raw.*`). Their parameter types differ:
   `hl.Bytes` and `hl.Abstract<"…">` on one side, `cpp.Star<…>` on the other. Code written once
   for "Haxe over Flight's C functions" therefore needs its own adapter per target. A typed facade
   per function, as the generated `flight.*` modules already give for much of the API, would let
   one source compile for both.
   On hxcpp the raw externs are also not callable as generated for most of these functions. They
   declare every pointer parameter as `cpp.Star<cpp.Void>`, but the C prototypes take typed
   pointers (`FlightWgpuBuffer *`, `const uint32_t *`, `FlightNode *`). C++ will not convert
   `void *` to those implicitly, and hxcpp types its argument temporaries from the extern, so a
   Haxe-side cast does not help. openfl-flight's adapter (`FlightRaw`) works around this by
   calling the C function through `__cpp__` with casts taken from `flight_ffi.h`. Also, a raw
   `void *` cannot live in hxcpp's `Array`, `Map`, anonymous objects or reflective constructors,
   so the adapter boxes handles on hxcpp. A typed facade would need an equivalent boxed handle
   type.
2. **HL/C-callable prim names in the hdlls.** `flight.hdll` exports its prims as
   `flight_hl_<name>` (plus the `hlp_<name>` lookup table), while HashLink/C-generated code calls
   `flight_<name>`. The OpenFL codec hdlls export only `hlp_` tables. Building an HL/C app against
   the SDK therefore needs symbol renaming at link time (`objcopy --redefine-syms`) and stubs.
   Exporting `<lib>_<name>` as HashLink's own C build expects would make HL/C a supported target.
   HL/C is worth supporting: there, Haxe pixel loops ran at native speed.

## flight-hx: desktop bindings in the clone, and host features without patching the profile

**open (2026-12-25).** Found making a plain flight-hx clone, registered with `haxelib dev flight`, serve
openfl-flight's browser and desktop builds (the install item).
1. **A clone works for the browser after `npm ci` and `npm run rehydrate` alone.** The committed
   `generated/externs` are the default profile's, which is what the browser build compiles against,
   and the locked Flight source bundles. Nothing else is generated.
2. **Desktop builds need different bindings.** openfl-flight's desktop package adds 674 extern
   files to the committed set and changes 160, without removing any: the host APIs behind the desktop
   profile's features (`AudioCodecsHost*`, `CanvasHost*`, the GL and WGPU custom draw and render
   target types, `FlightNativeWindowDescriptor`, `CookieJar`). flight-hx's own `desktop` profile
   adds most of them; openfl-flight's additions to that profile (`host-shell`, `host-video-gl`,
   `host-video-wgpu`, the `FLIGHT_HOST_CANVAS` section the Winit host links, and wgpu's `glsl` and
   `naga-ir` for Stage3D) add the rest. So the clone's committed externs cannot serve a desktop
   compile, and lime-flight's tools regenerate them when it builds Flight's library
   (`lime/tools/flight/flight-native.mjs`).
   **Ask:** commit the desktop profile's externs beside the default ones (for example
   `generated/externs-desktop`), selected by `Package.configure()` for hl and cpp, so a clone serves
   desktop compiles too and only the native library is built locally.
3. **Host features without patching `host-profile.mjs`.** openfl-flight rewrites the desktop
   profile's feature and define lists in a temporary checkout
   (`lime/tools/flight/build-flight-desktop.mjs`), and checks the text it replaces so a change fails loudly.
   **Ask:** let `tools/externs/generate.mjs` and `tools/native/build.mjs` take extra features
   (`--features host-shell,…` with their matching `FLIGHT_HOST_*` defines), or add these features to
   the `desktop` profile, so a consumer selects them without editing the tools.
4. **Binaries in a clone.** `include.xml` names `native/bin/<platform>/libflight_ffi.so` as an asset,
   which a clone does not have until `npm run native:build`; Lime's tools stop on the missing asset
   while reading the project. lime-flight points the `flight` haxelib at the package lime-flight's tools build before
   it reads a native project. **Ask:** guard those assets with the file's existence, or let
   `flight_native=<dir>` name where the binaries are.

## Multi-pass filter chains on custom shader effects

**Partly answered at 29972c0c** (chain inputs, blend and sampling, node snapshots; see B-10 (f) below for what moved and what is still asked). Original ask: OpenFL's Stage filters run as passes over a baked copy of a display object. The
single-input passes now run as Flight custom shader effects
(`-D openfl_flight_desktop_filter_effects`; see
[the triage](flight-adapter-triage.md#stage-filter-passes-on-flight-custom-shader-effects-review-beb0f814)).
These are the blur, the alpha blur of glow and shadow, and the inner-glow alpha inversion.
Four pieces of the desktop-filters pass runner have no stock path yet. Each ask is general,
not OpenFL-specific.

1. **An effect input that names the chain's original input.** The glow, shadow and bevel
   combines sample both the blurred result and the unfiltered object. They need knockout,
   inner and hideObject. A custom shader effect sees only the previous pass (`u_texture0`, or
   group 1 binding 0) and caller `Bitmap`s. The ask: a reserved bitmap-input name, or a
   bindings flag, that binds the chain's source target, and optionally a named earlier step's
   output. It would cover GL and WGPU, and both `apply_*_effects_to_render_texture` and node
   effect chains.
2. **A blend mode per effect pass.** `ShaderFilter.blendMode` composites a pass onto its target
   with add, multiply, screen, subtract, darken or lighten. Flight's custom shader effect
   always replaces (WGPU) or draws without blend state (GL). The ask: an optional blend preset
   on `CustomShaderEffect`, applied to the pass's output target.
3. **Sampler state per input.** `ShaderFilter` inputs choose nearest or linear filtering and
   repeat or clamp per axis. Flight binds every custom effect input with the effect pass's
   linear, clamp-to-edge sampler. The ask: per-input filter and address modes in the bindings
   (WGPU) and on the effect (GL).
4. **A node filter cache.** The runner bakes a node into a padded target with the node's
   matrix and runs the chain with ping-pong targets. It keeps the input when a filter asks for
   it, caches the result by content and parameter revisions, and composites the cached result
   in place of the node. Flight has the pieces: render caches, render textures and
   `apply_{gl,wgpu}_effects_to_render_texture`. It has no node-level filter that ties them
   together with padding, matrix and cache invalidation. The ask: a node effect list whose
   chain runs over a padded cache of the node and is reused until the node or an effect
   changes.

Also, in passing: the WGPU custom shader effect creates a uniform buffer and a bind group on
every draw. The other WGPU effect passes use a uniform ring
(`EFFECT_UNIFORM_SLOTS`). Reusing that ring would save two allocations per pass. On Winit
with hxcpp, the effect lane is about 10% slower than the runner's own passes. The cause is not
isolated; these allocations are one candidate (see the triage).

## Portable CPU vector rasterization

**open.** Flight rasterizes shapes through Cairo on the desktop and through
WGPU or WebGL elsewhere, but has no CPU rasterizer that runs on every
target. Without a document, Flight ESM in Node cannot rasterize Graphics,
text or shader fills for `BitmapData.draw`, so openfl-flight refuses such
trees there ([Portable BitmapData.draw](flight-gaps.md#portable-bitmapdata-draw)).
A portable rasterizer with an anti-aliasing model matching the Cairo
renderer would let the portable path draw vector content too.

## Bitmap storage in Cairo byte order

**open, workaround.** `Bitmap.format` can name `Bgra8Unorm`, but the CPU
pixel operations (`getBitmapPixel`, `setBitmapPixel`, regions, filters and
copies) always index `data` as RGBA. A Cairo ARGB32 image on a
little-endian machine is premultiplied BGRA. If every CPU operation honored
`format`, and a binding exposed the stable pixel pointer and stride, a
caller could give Cairo the bitmap's own memory as OpenFL 9.5.2 does with
its image buffer. openfl-flight currently keeps a separate Cairo surface
per BitmapData and copies changed pixels in both directions
([BitmapCairoView](../src/openfl/display/_internal/BitmapCairoView.hx)).

## Bitmap transform pixel centers

**open, workaround.** `transformBitmap` maps each destination pixel's
integer index through the matrix, then rounds (nearest) or floors
(bilinear) the result. Image scalers and GPU samplers map the pixel center,
`index + 0.5`, and treat source pixel `i` as centered at `i + 0.5`. With
index mapping, a 2x nearest upscale changes source column one destination
pixel early. The TypeScript and Rust versions also disagree on a tie at
`-0.5`: `Math.round` gives 0 and `f64::round` gives -1. A center
convention, or a documented option for it, would let callers pass the plain
inverse matrix. openfl-flight offsets the inverse matrix by half a pixel,
with a small bias against ties
([PortableBitmapDraw](../src/openfl/display/_internal/PortableBitmapDraw.hx)).

## Canvas texture uploads can miss the canvas's latest draws in Chromium

**open.** Under CPU or browser load, Chromium can upload a 2D canvas as a WebGL texture without the draws issued
to that canvas just before. Flight's WebGL renderer uploads canvas sources directly:
- `render-gl` `glDraw.ts` uploads canvas-backed shapes and text with `texImage2D(..., imageSource)`;
- `glTextureUpload.ts` `uploadGlTextureElement` uploads decoded DOM elements.

So a canvas that is drawn and uploaded in the same frame can show stale content under load. This was observed in an
application on another renderer: the same calls, with text redrawn twice in a frame and the first draw shown.

Tested under the same load:

| Flush before the upload | Result |
|---|---|
| `getImageData(0, 0, 1, 1)` on the canvas | prevents it |
| a one-pixel `drawImage` of the canvas into a scratch canvas | does not prevent it |
| a CPU-backed (`willReadFrequently`) canvas | does not prevent it |

The pixel read costs a synchronous readback:
- in a stage with 100 text canvases changing every frame, about 0.03 ms per upload, about 2.8 ms per frame idle and 6.7 ms busy;
- vector shapes drawn as geometry make no canvas uploads, so they pay nothing.

Ask:
- an option in the web host or `render-gl` that commits a canvas source before uploading it;
- or a documented hook that lets a caller wrap the context's `texImage2D`/`texSubImage2D`.

Workaround here: the host layer wraps those two methods on the context instance it gets from
`createWebGlContext` (`openfl/src/openfl/_internal/flight/WebGlCanvasCommit.hx`). A standalone repro is drafted for the browser
vendor in agents/chromium-canvas-upload-race.md.

## HashLink JIT and call-granularity performance

**open.** Evidence for Flight to evaluate: what managed Haxe per-pixel loops cost on each native Haxe target
against Flight's own code, and which Flight entry points would let a caller avoid them. The HashLink JIT is not a
target this consumer ships fast on; the numbers are here as performance feedback.

Setup: AMD EPYC (16 cores), Linux, Xvfb, Winit host, Flight 29972c0c SDK. Bitmaps are 1024x1024 premultiplied
RGBA (1,048,576 pixels); times are medians of 5-6 runs. Bench: `test/display-smoke/src/NativeBitmapOpsBench.hx`,
built with `node lime/tools/flight/build-flight-app.mjs <hl|cpp> <SDK> test/display-smoke/src NativeBitmapOpsBench <out>`
and run under `xvfb-run` with `OPENFL_FLIGHT_TEST_BACKEND=winit`. HL/C uses the recipe in
[the triage](flight-adapter-triage.md#per-pixel-haxe-on-hxcpp-and-hashlinkc-review-6a552b0d) (earlier run, same
bench). Every Haxe row reads and writes the region once through Flight (`extract_bitmap_pixels`,
`write_bitmap_pixels`); pixels match the native row exactly (0 differing).

| Path | Native (Flight or Rust) | hxcpp | HL/C | HL JIT |
|---|---|---|---|---|
| Colour scale-bias, per pixel (Haxe: channel tables + unpremultiply table) | 9.0-9.7 ns/px called from hxcpp, 18-46 ns/px from HashLink | 9.0-9.7 ns/px | 9.6 ns/px | 47-60 ns/px |
| Threshold (compare, mask, write) | no exact native rule | 41-46 ns/px | 37 ns/px | 82-84 ns/px |
| Unpremultiply a region into another (Haxe: 64K table) | 1.2-1.3 ns/px | 5.4 ns/px | not measured | 28.5 ns/px |
| Premultiply a region into another (Haxe: per-alpha multiplier) | 1.6 ns/px | 4.2 ns/px | not measured | 24.9 ns/px |
| Per-pixel read loop vs one bulk read + conversion | | 33 vs 28-29 ns/px | 66-68 vs 27-30 | 113-118 vs 83-91 |

CPU filter passes, ms per 1024x1024 frame (Haxe alpha and colour passes around Flight's blur and convolution
effects; there is no native counterpart to compare):

| Filter | hxcpp | HL JIT |
|---|---|---|
| Glow, outer | 121 | 330 |
| Glow, inner | 77 | 236 |
| Bevel | 75 | 239 |
| Convolution 3x3 | 73 | 322 |
| Drop shadow | 124 | 383 |

Call granularity, scale9 paint remap of a 40-command shape: Rust 54-57 us; hxcpp 158-161 us (about 3x);
HL/C 265-305 us and HL JIT 269-283 us (about 5x). The cost does not move between compiled and JIT Haxe, so it is
the number of C calls per token, not Haxe code speed
([triage](flight-adapter-triage.md#per-pixel-haxe-on-hxcpp-and-hashlinkc-review-6a552b0d)).

Reading: compiled Haxe (hxcpp, HL/C) reaches native speed on table-driven per-pixel rules, and beats the native
scale-bias with tables. Simple conversion loops stay 3-4x behind native on hxcpp because native code moves whole
rows with wide operations. The HashLink JIT is 3-5x slower than compiled Haxe on every loop.

Flight-side changes that would help, per path:
1. **Bitmap size and histogram readable from Haxe.** Every bitmap CPU operation already has a native entry in the
   generated facade (`applyBitmapColorScaleBias`, `transformBitmap`, `compositeBitmapRegion`, `mergeBitmap`,
   `copyBitmapChannel`, `copyBitmapPixels`, `getBitmapColorBoundsRectangle`, `getBitmapHistogram`). A managed caller
   still needs native glue for two things: a `Bitmap`'s width and height (no accessor, so a region "to the bitmap's
   size" cannot be built), and `BitmapHistogram`'s bins (an opaque handle in Haxe). With both accessors, the
   caller's native dispatcher for these operations goes away.
2. **Region alpha conversion as one call:** copy a source region into a destination region converting
   premultiplied to straight, straight to premultiplied, or forcing opaque alpha. Today only whole-bitmap
   conversion exists, so callers loop per pixel (4-20x slower than native, table above).
3. **Premultiplied source-over of a region** with an opaque-destination flag, matching the straight-alpha
   source-over rule `compositeBitmapRegion` already uses: the caller's native loop for this is SIMD-wide and a
   managed loop cannot match it.
4. **Filter alpha passes inside effects:** knockout, inner and hide-object modes for glow, shadow and bevel as
   effect options, or a bulk alpha-mask combine of two regions. The Haxe passes above spend most of their time
   reading alpha per pixel after Flight's blur.
5. **Typed facades identical on hl and cpp** (open above) and the flat command buffers (answered at 29972c0c)
   remove the per-token call cost behind the scale9 number.

## Opt-in Linux popup and tray menus

Low priority (user ruling, 2026-12-21). Lime 8.4 shows Linux context menus through GTK 3 under X11 and tray icon
menus over D-Bus (AppIndicator). By ruling, openfl-flight and lime-flight add no GTK backend and do not load GTK,
so on Linux `NativeMenu.getSupport()` is 0 and menus are made but not shown (see "Divergence: no Linux context or
tray menus" in `flight-gaps.md`). The ask is an opt-in Linux host capability for popup (context) menus and tray
icons with their menus:

- outside the default native bundle, loaded at run time as OpenAL is, so an application that does not use it
  carries and loads nothing;
- reporting itself unsupported, with an explanation, where GTK (or the D-Bus tray host) is absent;
- popup menus at a window position, with items, separators, submenus, check states, enabled states and key
  labels, reporting a selection and the menu's close;
- tray icons with an image, a tooltip and a menu, reporting clicks with their positions.

A window menu bar stays unsupported on Linux, as in stock Lime.

## 2026-12-21 Flight 524eb196 re-pin (flight-hx dfbafe0a)

Flight-hx dfbafe0a pins Flight develop 524eb196, 41 commits past 29972c0c. The generated `FlightC` externs match the
new SDK with no change. Each item review asked about, adopted or skipped:

- **Winit surface alpha (f15c1eb8): `winit-surface-alpha.patch` is deleted.** It had left the applied list at
  7ce83179 (Flight db412ead) but stayed on disk, and it no longer applies. Flight now configures the Winit surface
  with an alpha mode the surface supports (`get_opaque_window_composite_alpha_mode`), which is what the patch did.
- **Winit X11 focus (c395dc8d): adopted; `winit-focus-request.patch` is deleted.** Flight now holds a focus request
  until the window is viewable and activates through `_NET_ACTIVE_WINDOW` or input focus, which is what the patch
  did. OpenFL's `NativeWindowTest.test_activate` passes on Winit HashLink without it. `test_closing` failed once on
  Winit HashLink under load and passed on two idle reruns; the old SDK (29972c0c) shows the same flake.
- **Winit X11 iconify (b472e936): adopted, but `winit-x11-notices.patch` stays.** Minimize and restore now come
  from ICCCM `WM_STATE`. With Flight's state, visibility and expose observers alone (an SDK built without the
  patch), `LimeX11WindowNotificationsProbe -D borrow_openfl_window` on Winit (xvfb, no window manager) receives
  `hide,show,expose,expose,expose,maximize,expose,restore,hide,show,expose,expose,expose` for unmap, map, expose,
  maximize, normalize, minimize, restore and reparent. Lime expects
  `hide,minimize,restore,show,expose,expose,maximize,expose,restore,expose,hide,minimize,restore,show,expose,expose,expose`.
  With no window manager nothing writes `WM_STATE`, so neither a withdrawn window nor the driver's iconify is
  reported minimized, the following maps are not reported restored, and the normalize gets no expose. With the
  patch the probe passes. Asks, unchanged in substance: report an unmapped window as minimized and its map as
  restored, as SDL does, and expose after a maximized window is restored. The patch re-applies with context
  changes only.
- **SDL pointer lock (902aa13c): adopted; answers the pointer-lock ask.** On the creator thread the lock now settles
  in the call, so `openfl_desktop_window_set_mouse_lock` uses Flight's pointer-lock capability on SDL as it already
  did on Winit. The overlay no longer calls `SDL_SetWindowRelativeMouseMode` or `SDL_GetWindowRelativeMouseMode`.
  `LimeMouseLockProbe` passes on SDL and Winit, plain and across a focus change, and Lime's `WindowStateTest` passes
  its mouse-lock cases with `LIME_TEST_MOUSE_LOCK=1` once lime-flight keeps one lock for the process (Lime #2578).
- **Winit surface alpha mode (f15c1eb8): noted, no change.** It makes an opaque Winit surface require a supported
  alpha mode and reports the configured one. It does not give a transparent window, so the transparent-window
  work (builder queue item d) is unchanged.
- **Transparent GL chain pixels (d8c6c535): adopted with the pin.** It applies inside the GL effect chains the
  filter runner already uses (B-10 f); no code here changes.
- **Rich text into caller-owned pixels (379fb030): not yet adopted.** It draws through the Canvas renderer's rich
  text painter with a host-lent canvas surface. `BitmapData.draw` of a text field draws through the GL renderer's
  painter on the overlay's tiny-skia canvas (`flight-canvas.patch`) so it matches the stage. Replacing it needs
  pixel parity on `PublicDesktopTextProbe`, to be measured.
- **Region alpha, premultiplied composite, alpha-mask combine (a73ec129) and bitmap size and histogram bins
  (bbee57a4): answer asks 1 to 4 of the bitmap operations list above.** Measured over every byte pair:
  - `combine_bitmap_alpha_mask` equals OpenFL's `copyPixels` mask rounding exactly. It is adopted: one Flight
    call replaces the Haxe read, loop and write on native and the web route. `BitmapMaskCaptureProbe` passes
    on web, HashLink and hxcpp, and the display fixture scenarios pass.
  - `composite_premultiplied_bitmap_region` and `copy_bitmap_region_with_alpha` round to nearest, which is
    Lime 8.4's new `RGBA` rule. The OpenFL 9.5.2 fixtures were captured with Lime 8.3.2's rule (premultiply
    by `ceil(a * 65536 / 255) >> 16`, unpremultiply by `round(c * 255 / a)`), and the overlay keeps it.
    Flight differs on 31,770 of 65,536 premultiply pairs, 28 unpremultiply pairs, and about half of
    translucent composites (up to 2 levels). Not adopted. Ask: an optional rounding mode (Lime 8.3.2's
    table) on both, so the overlay's composite and transfers can retire.
- **Compressed mip edges (d2df1897): adopted; `wgpu-compressed-edge-blocks.patch` is deleted.**
  `NativeStage3DWgpuResourcesProbe` (mipmapped BC and cube ATF uploads) passes on Winit WGPU in the overlay lane and
  the stock lane without it, and on SDL.
- **FFI validation fixes (cf818fe9, ae87ff06, d969101c, 3518f6f7, 784aaa10, 607539f6): adopted with the pin.**
  The overlays build against them unchanged.
- **Checks at this pin.** Native gate 153 pass, 6 fail (the npm and Royale setup steps 154 to 159, as before). The
  Lime app/system/ui regression set: 227 tests, 571 assertions pass and the same 4 fail as at 29972c0c.

## 2026-12-18 Flight 29972c0c host results and asks

At 29972c0c (flight-hx a659a6e6) all 32 host probes pass on SDL and Winit, with the same outcomes as 6b9d6892. The generated `FlightC` externs match the SDK, and shared host code compiles fully on HashLink and hxcpp.

- **Adapted.** `flight_create_wgpu_sampler` now takes a sampler descriptor in C as well as TS. Stage3D's WGPU samplers build one, set the filters and free it, and the old defaults are unchanged. `getShapeCommandTokenNumber/Boolean` now return through typed references on HashLink; scale9 painting reads them as values. The indexed and resources Stage3D WGPU probes pass on SDL and Winit in both the overlay lane and the stock lane, with identical pixel hashes. The scale9 triangle, gradient-stroke and bitmap-stroke smokes pass on HashLink and hxcpp, SDL and Winit.
- **Patches.** Flight did not change `flight-host-winit` or `gl_rich_text.rs` between 6b9d6892 and 29972c0c. `winit-x11-notices`, `winit-surface-alpha` and `flight-canvas` stay as reported, and all three apply cleanly.
- **Bulk command recording stays open for WGPU.** 87ec819b records many GL custom draws in one batch. The Stage3D lane that measured the per-command cost runs on WGPU, so the ask above stands for WGPU.
- **Ask: Winit window focus on X11 (patch `lime/native/flight/desktop-window/winit-focus-request.patch`).** The Winit host's window focus capability calls winit's `Window::focus_window`. On X11 that sends a `_NET_ACTIVE_WINDOW` client message, and does nothing at all while winit still considers the window not yet visible. This causes two failures:
  - Focusing a window in the same turn that shows it is dropped, because the window is not mapped yet.
  - Without an EWMH window manager (for example a bare X server) nothing answers the message, so the window never receives focus.

  SDL's X11 backend asks the window manager through `_NET_ACTIVE_WINDOW` when `_NET_SUPPORTED` lists it, and otherwise raises the window and calls `XSetInputFocus` itself. The patch does the same in `x11_window_state.rs`:
  - a focus request on an unmapped window is held, and the observer's `MapNotify` applies it;
  - activation sends `_NET_ACTIVE_WINDOW` when the window manager supports it, and otherwise raises the window and sets input focus;
  - other window systems keep `focus_window`.

  The patch carries no OpenFL names and can be taken as is.

### Adopting 29972c0c capabilities (B-10)

Measured on Linux x64, xvfb, lavapipe (the only GPU here), HashLink and hxcpp, SDL and Winit.

- **Pointer lock status (9f7c8fea6, then c48528bd5's pending read): not adopted.** On SDL a lock or release request is queued and settles at the next pump (Flight's `sdl_window_controls.c`: poll is -1 until `flight_pump_sdl_host`). Lime's `mouseLock` getter must report the new state at once, so the overlay keeps SDL relative mouse mode. Winit's capability completes synchronously and was already used. Ask stays open: apply SDL pointer lock synchronously on the creator thread, or expose the applied state.
- **Windowless locale and user folders (c48528bd5): adopted; answers the ask above.** `NativeDesktopLocale` calls `getSdlServicePreferredLocale` / `getSdlServiceUserFolder` before any window exists; `lime/native/flight/desktop-locale` is deleted. `NativeLocaleSmoke` (zh-TW, pt-BR) and `NativeUserFoldersProbe` pass on HashLink and hxcpp. Generator note: the top-level `flight.HostSdlServices.getSdlServiceUserFolder` types its folder kind as `SdlServiceGamepadEventKind`; the `_fn` wrapper is typed `Int`.
- **Nine-slice mapper from values (272497596): answered, not adopted** (adopted for geometry at Flight 211bba2d, below). It applies the same axis rule as the overlay, but `flight_map_scale9_shape_commands` passes no bounds state, so per-shape registered remaps (OpenFL's `drawTriangles`) do not run through it, and the overlay already maps geometry in Rust. "Keep the fastest" kept the Rust remap and deleted the Haxe one: per 40-command mapping, Rust 55–57 µs (HashLink SDL/Winit), 55–97 µs (hxcpp); Haxe 257–308 µs (HashLink), 158–238 µs (hxcpp).
- **Flat shape command streams (5dd82d689): adopted.** Graphics commands reach the overlay in Flight's buffer format instead of JSON (see flight-gaps). `GraphicsCommandBench`, µs per public Graphics command: HashLink 6.6–7.4 → 3.9–4.5, hxcpp 2.8–3.2 → 1.7–2.1, on SDL and Winit.
- **Shaped glyph read and reposition (5ddb77346): half the ask.** `getShapedRunGlyphInto` / `setShapedRunGlyphPosition` are bound, but the whole-pixel rounding runs inside the shaper's measure callback during layout, and `flight_create_text_measure_function` still has no native-Haxe binding. `round_desktop_text_advances` stays in Rust.
- **Device limits and downlevel flags (de11e5bda, 223ce88bc): adopted; answers "WGPU device limits from C".** The stock Stage3D lane chooses storage arrays from `vertex_storage`, `max_storage_buffers_per_shader_stage` and `max_inter_stage_shader_variables` instead of building a probe pipeline. The reads take the host's device carrier, not the render state (passing the state crashed). Storage is chosen on Winit; 1000 varying draws: 10.8 ms Stage3D / 17.2 ms frame, as before.
- **Immediates (4ee1e6188): not usable on desktop.** Neither desktop host requests `wgpu::Features::IMMEDIATES` (SDL requests no features, Winit only compression), so a pipeline with an immediate range is refused. Ask: request it when the adapter has it.
- **Caller-owned targets, stencil, blend components, colour mask, readback (5bc7bbd4, 8e8e3b78, 11014a25, deaa56ac, 0e5db35a, 44096f66): adopted in the stock Stage3D lane;** `lime/native/flight/desktop-stage3d-stock` is deleted. See [flight-stage3d-stock.md](flight-stage3d-stock.md). The `lime/native/flight/desktop-stage3d-wgpu` overlay lane keeps its own wgpu targets: moving its stencil and render-to-texture onto Flight targets means replacing the overlay with the stock lane, which is the lane decision still open.
- **Effect chains (394a67c43, 69b949371, 523188202): adopted on GL for filters that read their original input; WGPU unchanged.**
  - What moved: on SDL GL, a filtered node whose filter list has a pass reading a filter's original input (glow, drop shadow and bevel combines, and any `ShaderFilter` flagged that way) now runs every pass as a Flight custom shader effect through `apply_gl_effects_to_render_texture`. The original is the chain's source for the first filter and the previous filter's named output (`set_effect_step_name`) for later ones; samplers read it through `set_custom_shader_effect_chain_input`, with per-input sampling and an explicit `replace` blend. The node bake, padding, matrix and revision cache stay in the runner: `bake_gl_effect_cache` re-bakes on every call and pads symmetrically.
  - Checks: the `StageFilterBench` still grid (16 blur, glow, drop shadow and bevel variants, inner, knockout, hide object, and two-filter chains) is pixel-identical to the runner (AE 0); `PublicDesktopStageProbe` passes on SDL and Winit with a frame identical to before.
  - Cost, `StageFilterBench` 50 animated quality-3 sprites, SDL, ms per frame: HashLink runner 108–130, chain 130–148; hxcpp runner 101–137, chain 113–135. The chain adds fixed work per filtered node: three leased render textures, a copy for each named step, and a blit of the result into the node's cache. Asks: let the driver write into a caller target (the cache) and let a named step be read in place without the copy.
  - What stays on the runner's own passes, each a general ask: a chain whose filters do not read an original (no gain, identical pixels); bitmap inputs (Flight binds a bitmap input without the row order the runner uploads, so samples flip; ask: an input orientation flag); blend modes other than replace and add (`ShaderFilter` uses multiply, screen, subtract, darken and lighten, and the runner composites a final pass's mode; ask: blend factors or more presets, as WGPU custom pipelines now have); axis-specific wrap (ask: per-axis address modes); integer uniforms (Flight uploads floats); reads of `openfl_TextureSize` (the runner sets it; ask: a texture-size uniform for custom shader effects). Runner shader passes therefore cannot be deleted yet.
  - WGPU: not moved. Flight's WGPU custom shader effect takes WGSL in its own binding layout with the uniform layout declared at registration, so each combine needs a WGSL port (as the three single-input passes have) and user `ShaderFilter`s need GLSL-to-WGSL translation (only in the stock SDK feature) plus layout reflection. The WGPU effect lane is also still opt-in because of the per-draw uniform buffer cost recorded above.
- **GL custom-draw batching (87ec819b): not applicable.** Stage3D on SDL GL runs through the raw GL command layer (`native/stage3d`, `lime._internal.flight.NativeGLCommands`), not Flight's GL custom draws, so no GL path here records custom draws to batch. The WGPU bulk ask above stays open.
- **Block-compressed textures (c88713d4): adopted with a patch.** Winit requests the adapter's compression features, SDL none, so the stock lane uploads BC1/BC3 directly on Winit and decodes on the CPU on SDL. Ask: the SDL host could request compression features as Winit does. Bug, patched neutrally (`wgpu-compressed-edge-blocks`): `write_wgpu_texture` passed a level-edge region's logical extent to wgpu, so mip levels under one block were refused.

## 2026-12-17 Flight 6b9d6892 host results and asks

At 6b9d6892 (flight-hx a735a08d) every host probe passes on SDL and Winit (hxcpp, plus HashLink secondary windows), the generated `FlightC` externs match the SDK, and shared host code compiles on HashLink and hxcpp. The Flight functions this pin removes (`bevelBitmap`, `convolveBitmap`, `freeShapeScale9Mapper`, the bevel and convolution option constructors, `applyCustomShaderEffectToGl`) had no callers here. `flight-canvas` needed only its `crates/flight-ffi/Cargo.toml` hunk rebased.

- **X11 window state sequence · `flight-host-winit`.** ecb58d7e0 orders occlusion with reparent mapping, and the sequence is now almost Lime's. With the overlay on Flight's observers and `winit-x11-notices` off, `LimeX11WindowNotificationsProbe` receives `hide,show,expose,expose,maximize,expose,restore,expose,hide,minimize,restore,show,expose,expose,expose`. Lime (SDL2) expects `hide,minimize,restore,show,expose,expose,maximize,expose,restore,expose,hide,minimize,restore,show,expose,expose,expose`. The only difference: the first unmap and map, before any iconify, are not reported as minimize and restore. The later identical unmap and map are. Ask: report an unmapped window as minimized and its map as restored from the first transition. `winit-x11-notices` stays until then.

## 2026-12-17 Flight 97fe0b0f host results and asks

- **Screen saver default: retired.** b7767e04a applies the default after the first video startup. `sdl-allow-screensaver.patch` is deleted; clipboard and screen timeout probes pass on SDL and Winit.
- **GL Scene2D proxies typing: retired.** The generator now types them `GlScene2DRenderProxies`; the local typedef is gone.
- **X11 notices: still open.** With Flight's observers only, `LimeX11WindowNotificationsProbe` (Winit on X11, xvfb, no window manager) receives `hide / show,expose,expose / expose / maximize,expose / restore,expose / hide,minimize / restore,show,expose / hide,show,expose,expose` for unmap, map, expose, maximize, normalize, minimize, restore, reparent. Expected `hide,minimize / restore,show,expose,expose / expose / maximize,expose / restore,expose / hide,minimize / restore,show,expose / expose,expose,expose`. Ask, stated generally: (1) report an unmapped (withdrawn) window as minimized through the state observer, and restored when mapped again, as SDL does; (2) a reparent with no visibility change should report no hide/show even without a window manager. The patch stays in the dev lane.
- **Overlay API moves absorbed:** the native window owner now lends the SDL host through `flight_host_native_loop::borrow_sdl_native_window_mut`; open-file dialog options gained `title` and `starting_directory`.
- **WGPU device limits from C.** Report whether the device supports read-only storage buffers in the vertex stage (and the related downlevel limits, such as the highest usable inter-stage location). Today a caller must build a throwaway pipeline to find out; the stock Stage3D lane does exactly that (agents/flight-stage3d-stock.md).
- **flight-hx bindings missing for C symbols that exist** (needed by a Haxe-only Stage3D): render pass begin/end, custom draw begin/end, the custom draw set/draw commands, and `flight_translate_glsl_to_wgsl` (also behind the opt-in `glsl-to-wgsl` feature).
- **Host pieces moving to Haxe (asks, stated generally).** See [flight-native-inventory-97fe.md](flight-native-inventory-97fe.md).
  - A C query (or a non-aborting setter) for an empty capability slot. `flight_set_window_opacity` panics through `extern "C"` and aborts when the host has no opacity slot (Winit off X11), so a C or Haxe caller must guess from the environment.
  - Preferred locales and user directories without a window host: from the SDL service host or a host-free call. Applications read them before any window exists.
  - Haxe bindings for the callback-taking dialog calls (`flight_show_open_file_dialog`, `flight_show_save_file_dialog`, `flight_show_open_directory_dialog`), or a poll-style variant like the pointer-lock request/poll pair.
  - Pointer lock: a synchronous outcome where the backend applies it at once (SDL relative mode), or a readable current state, so a caller can report it immediately.
  - Screen info: physical-mm DPI, safe area and orientation, which desktop callers still read from SDL video.

## 2026-12-16 Flight bc25c07a host results and asks

At bc25c07a (flight-hx e6e8aedb) every host probe passes on SDL and Winit (hxcpp, plus HashLink secondary windows) with two Flight patches kept. `bindgen-typed-host-carriers` is deleted: the desktop SDK generates with the GL section on and HashLink windows load.

- **Scene2D GL proxies still typed as the render state · `flight-bindgen`.** The second afc19e5d generator failure remains: `createGlScene2dRenderProxies` returns `Null<GlRenderState>` and `prepareGlScene2dRender` takes `GlHostPointer`. OpenFL now names the proxies `GlRenderState` and casts at prepare. Ask: a distinct `GlScene2DRenderProxies` carrier, taken by `prepareGlScene2dRender`.
- **X11 window state sequence · `flight-host-winit`.** With `subscribe_state`, `subscribe_visibility` and `subscribe_expose` on X11 and our notice source off, `LimeX11WindowNotificationsProbe` receives `hide / expose,show / expose / maximize,expose / restore,expose / hide,minimize / restore,expose,show / hide,show,expose,hide,show,expose,hide,show` for unmap, map, expose, maximize, normalize, minimize, restore, reparent. Lime (SDL2) expects `hide,minimize / restore,show,expose / expose / maximize,expose / restore,expose / hide,minimize / restore,show,expose / expose,expose`. The differences: an unmapped window is not reported minimized and its map not restored; expose is reported before show; a transient reparent is reported as three hide/show pairs instead of only its exposes. `winit-x11-notices` stays.
- **Screen saver default through the hint · `flight-host-sdl`.** a6857bca9 sets `SDL_VIDEO_ALLOW_SCREENSAVER` before video starts. In a Winit process the SDL service host runs windowless X11 video, and with that hint its first clipboard read times out and SDL then owns the selection empty (`PublicClipboardProbe` on Winit: "Unexpected clipboard format count"). [`sdl-allow-screensaver`](../lime/native/flight/desktop-display/sdl-allow-screensaver.patch) is reworked onto `initialize_sdl_video`: read whether the application or environment set the hint and whether video already runs, start video, then `enable_screen_saver()`. Flight's `sdl_services_test` and `sdl_host_test` pass with it.
- **Winit screen copies.** Backdrop blends now call `enable_winit_host_screen_copy`; presented-frame capture is armed only for readback. The desktop stage probe's backdrop pixels pass on Winit.
- **Mixer `update`.** The echo and send processors implement `update`, keeping the delay line, cursor and shelf history; reconfiguring an echo mid-tail matches the fixture.

The other afc19e5d asks below are unchanged at bc25c07a.

## 2026-12-16 Flight afc19e5d host results and asks

Flight's patch review answered the edba4918 asks. At afc19e5d these host patches are deleted, with every host probe passing on SDL and Winit (hxcpp, plus HashLink secondary windows): `bindgen-native-host-types`, `flight-shell-process`, `sdl-touch-pointer`, `window-controls`, `winit-relative-mouse`, `winit-presented-readback`, `sdl-context-loss` and `flight-service-event-pump`. `sdl-allow-screensaver` and `winit-x11-notices` stay, as reported. One new patch is needed:

- **[Bindgen GL host facade](../lime/native/flight/desktop-scene/bindgen-typed-host-carriers.patch) · `flight-bindgen`.** 78bc1f08e gives `FLIGHT_GL` its own `Gl` facade. With the desktop host profile (`host-sdl`), extern generation then fails three ways, all reproduced on Flight with only flight-hx `0022`:
  1. The facade writes `GlScreenRenderTarget` and `GlCubeRenderTarget` as opaque host carriers over their typed modules, so `verify_direct_enum_fields` reports 20 errors (`color_space` getter/setter pairs missing) and generation stops. Fix: an opaque host type whose typed module exists becomes `Existing`.
  2. `return_host_type` names a handle from the last type in its ownership type, so `RenderProxies2D<GlRenderState>` now names the render proxies `GlRenderState` (the feature `Gl` matches). Fix: only a non-generic ownership type names the carrier; the proxies become `GlScene2DRenderProxies`. Test added beside the existing SDL case.
  3. `NativeWindow` is generated as `hl.Bytes`, but the HashLink shim lends `_ABSTRACT(FlightNativeWindow)`, so every HashLink app aborts at load (`flight_create_sdl_native_gl_window`: `PBBB_B required but PBBB_XFlightNativeWindow_ found`). Fix: map `FfiNativeWindowHandle` to that abstract (the hunk the removed patch carried).
  Flight test to add: run the desktop host profile's extern generation and an HL load of a native-loop window in CI.
- **Gamepad controls in SDL order.** The overlay keeps its own SDL event watch, because Flight's normalized ingress turns triggers into buttons and hats into buttons, and `get_sdl_service_gamepad_events` holds only the last pump's events while the service host is pumped from several places. Ask: mapped controls in SDL order with analog triggers and raw hats, or events kept until read. Also: runtime gamepad mappings after host creation, and the GUID string.
- **Winit screen refresh rate.** `monitor_to_screen` leaves `ScreenInfo.refresh_rate` at -1, so the current mode's rate is read from the display-mode list at the screen's physical size.
- **SDL window access.** The window and display overlays still call SDL directly. They now find the `SDL_Window*` by matching the lent raw window handle against SDL's per-window properties (X11, Wayland, Win32, Cocoa). The full list of these calls and their Flight replacements is in [flight-native-inventory-afc1.md](flight-native-inventory-afc1.md).
- **SDL screen saver and windowless X11 clipboard.** See the `sdl-allow-screensaver` row: with `SDL_HINT_VIDEO_ALLOW_SCREENSAVER` set before video starts, windowless X11 video in a Winit process loses its first clipboard read (1 s selection timeout) and then owns the selection empty. The patch now enables the screen saver after video starts. Worth an SDL-side look if Flight takes the screen-saver default upstream.
- **Prepare proxies typing.** `prepareGlScene2dRender` takes the proxies as `GlHostPointer`, so callers cast.

## 2026-12-16 Flight edba4918 asks without a patch

These came out of the edba4918 re-pin. Each is covered in our adapter today.

- **Winit host on a shared native loop.** SDL has `flight_create_sdl_host_on_native_event_loop`. Winit has only `flight_create_winit_native_window`, and Winit refuses a second event loop in one process. Our window overlay builds the Winit host entry on the process-lifetime loop and pumps each window with `ffi_pump_one_native_window`. Ask: a `flight_create_winit_host_on_native_event_loop` that matches the SDL one.
- **Window state queries.** `HostInputFocusCapability` only subscribes, `HostWindowFullscreenCapability` only sets, and `HostScreenQueryCapability` does not say which screen holds a window. Ask: a focus-state getter, a fullscreen getter or notice (one that includes changes made by the window manager), and the window's current screen id. Until then, `window-controls` keeps `platform_window` for Winit.
- **X11 notices through the upstream subscriptions.** With `subscribe_expose`, `subscribe_state` and `subscribe_visibility` enabled on X11 and our notice source off, LimeX11WindowNotificationsProbe on Winit received `expose,expose,maximize,expose,restore,expose,expose,hide,show,expose,expose`. The probe expects `hide,minimize,restore,show,expose,expose,maximize,expose,restore,expose,hide,minimize,restore,show,expose,expose,expose`. The driver unmaps, maps, exposes, maximizes, normalizes, iconifies, de-iconifies and reparents the window. Missing: hide on unmap; restore and show on map; minimize on iconify, where only hide arrives; restore on de-iconify, where only show arrives. `winit-x11-notices` stays until those arrive.

## 2026-12-13 Flight 27d25647 render patch removals

Flight `d342ca76e`, `f3f20685d` and `dfd3ec0ea` provide the WGPU blend
registry and independent RGB and alpha realizations used by the OpenFL tile
and filter overlays. The `wgpu-subtract-coverage.patch` and the hard-coded
backdrop realization in `wgpu-backdrop-pass.patch` are retired. The scoped
Stage3D pass-borrow and indexed-draw helpers now live in the desktop adapter.
Flight's existing custom draw and native render-pass APIs still provide
the encoder and handle operations. The [render re-pin matrix](flight-repin-27d2.md#render-and-wgpu)
records each replacement and its fixture gate.

## Class A patches at Flight `156f4dca`

The active manifest at OpenFL Flight `482b685d` contains 57 patches, with 45
class A capability or defect patches and 12 class C adapter extension patches.
The two WGPU FFI patches supply the narrow indexed draw and pass borrowing
helpers used by the Stage3D adapter and are class C. The class B rows in the
ledger describe retired patches. [Patch manifest](../scripts/flight-source-patches.mjs) · [Class definitions](flight-gaps.md#adapter-and-upstream-disposition)

The table links the exact checked-in patch for each class A entry. Tests in
the third column describe coverage to add inside Flight. The local patch
gate applies the patch stack to clean, pinned Flight source. Runtime test
ideas below specify upstream assertions and inputs.

### Web text layout and Scene2D renderers

| Patch and owner | Problem and behavior change | Flight test to add | Risk |
| --- | --- | --- | --- |

### Web render proxies and GL passes

| Patch and owner | Problem and behavior change | Flight test to add | Risk |
| --- | --- | --- | --- |

### Native font discovery, shaping and rich text

| Patch and owner | Problem and behavior change | Flight test to add | Risk |
| --- | --- | --- | --- |
| [Layout applies tracking once](../lime/native/flight/desktop-text/letter-spacing.patch) · `flight-textlayout` | Shaper-provided tracking can also be added by layout. Count it once and remove only the final tracking advance on each actual line. | Extend the patch's shaping test with wrapped runs, differing format spans and negative tracking. Compare glyph positions and line width with an independently counted advance. | Wrapping boundaries and format transitions change when an advance is removed. |
| [Font vertical metrics](../lime/native/flight/desktop-text/font-vertical-metrics.patch) · `flight-textlayout`, `flight-text` | Fixed ascent and descent estimates clip fonts whose actual metrics differ. Allow the host to supply vertical metrics and propagate them to labels and native raster sizing. | Supply fonts or a provider with notably different ascent and descent. Check line baseline, wrap height, and a descender pixel at the raster edge. Run the same sample without a provider. | A baseline shift can alter layout everywhere a provider becomes active. Validate units and fallback for missing metrics. |
| [Native tracked text rendering](../lime/native/flight/desktop-text/render-letter-spacing.patch) · `flight-scene2d-canvas`, `flight-scene2d-gl`, `flight-scene2d-wgpu` | Native renderer draws can diverge from layout when Canvas lacks tracking support. Set and reset supported text state or use positioned drawing where needed. | Render negative and positive tracking plus a plain following run through the three renderers. Compare nonempty columns and verify spacing reset. | Per-glyph fallback can change ligatures and draw cost. Check kerning and revision invalidation. |
| [Native Canvas text](../lime/native/flight/desktop-text-canvas/flight-canvas.patch) · `flight-ffi`, `flight-scene2d-gl` | Since afc19e5d, only two things: flight-ffi depends on `tiny-skia` under `host-winit` for the overlay's Canvas provider, and `draw_rich_text_to_canvas` and `layout_rich_text` are public so the overlay can draw a TextField into caller pixels. Outlines use the text host's outline functions. | A public way to draw one rich-text node into a caller canvas without a scene render pass, and a desktop SDK built with `host-canvas` so the overlay can use `create_native_canvas_host`. | Compared at bc25c07a ([results](flight-repin-bc25.md#flight-canvas-comparison)): on Flight's native canvas host, TextField pixels differ because `fill_text` re-shapes with unrounded advances and composites hinted glyph bitmaps. Turning the node's `fractional_positioning` off halves the difference, but glyph coverage still differs. Three neutral asks would let the patch go: a way to borrow the `tiny-skia` crate or a surface pixmap for a caller's rasterizer; a public "lay out and draw this RichText into this Canvas2DContext"; and canvas `fill_text` taking a run's advances from the layout context's shaper. |

### Native bitmap, shapes, GL and WGPU rendering

| Patch and owner | Problem and behavior change | Flight test to add | Risk |
| --- | --- | --- | --- |
| [WGPU Subtract coverage](../lime/native/flight/desktop-tiles/wgpu-subtract-coverage.patch) · `flight-render-wgpu` | Subtract can remove destination coverage along with color. Subtract premultiplied RGB while retaining backdrop alpha. | Read back opaque, partial-alpha and zero-alpha source and destination combinations with Subtract. Check all four channels and an unchanged Normal control. | It changes an existing blend mode across clients. The alpha assertion should pin the intended Flight contract. |

### SDL controller service and audio

| Patch and owner | Problem and behavior change | Flight test to add | Risk |
| --- | --- | --- | --- |

| [Developer build profile](../lime/native/flight/cargo-dev-profile.toml) · Cargo dev profile, a config file, not a source patch | Unoptimized MP3 decoding (nanomp3), text shaping and rasterizing, bitmap compositing and the bitmap bridge's JSON decoding slow developer builds. Apply scoped `profile.dev.package` optimization to those packages in Flight's `Cargo.toml`. | Run a fixed MP3 decode in dev and release, assert matching PCM, and record cold decode time and dev build cost. | Longer local builds and less convenient debugger stepping inside the decoder. |
| [Auxiliary echo ownership](../lime/native/flight/desktop-audio-samples/flight-aux-echo.patch) · `flight-ffi` | Auxiliary slot setup and send selection use Rust-owned mixer handles that the generated binding cannot represent. Put the slot lifecycle and send configuration on the Rust seam. | Verify exclusions for slot create, close, echo configure and sends. Send an impulse to the slot, then close it and confirm the next block is dry and the handle retires. | Slot deletion and queued audio can race. Keep the ownership check alongside a teardown test. |
| [Filtered-send ownership](../lime/native/flight/desktop-audio-samples/flight-filtered-sends.patch) · `flight-ffi` | Per-stream auxiliary gain and send setters also take mixer-owned handles. Route those calls through the Rust seam. | Check symbol generation and compare two streams using the same effect with different send gain and filter. | Updating a send must avoid mutating the shared effect or another stream's route. |

### SDL and Winit window lifecycle, input and display

| Patch and owner | Problem and behavior change | Flight test to add | Risk |
| --- | --- | --- | --- |
| [Native fullscreen state](../lime/native/flight/desktop-window/fullscreen-state.patch) · `flight-host-sdl`, `flight-host-winit` | Fullscreen writes have no source-of-truth getter. Query the actual native window state through both hosts. | Enter and leave fullscreen and pump events before reading. Compare host result with the native state and check a closed window. | Fullscreen changes are asynchronous on some compositors. Test after acknowledgement. |
| [Native IME candidate rectangle](../lime/native/flight/desktop-window/text-input-rect.patch) · `flight-host-sdl`, `flight-host-winit` | Text input consumers cannot place the platform candidate popup near a caret. Forward a logical window rectangle to the native input method. | Drive an off-origin caret at two scale factors and verify the native setter receives the translated logical rectangle. Exercise disable and reopen. | Platform coordinates and scaling differ. Ensure the placement uses the owning window. |
| [Pointer boundary events](../lime/native/flight/desktop-input/host-pointer-leave.patch) · `flight-host-sdl`, `flight-host-winit` | Consumers cannot subscribe to per-window cursor entry and exit. Expose ordered crossing callbacks with an unsubscribe handle. | Move a pointer between two windows and remove one listener mid-sequence. Assert one enter and one leave each, with no callback after unsubscribe. | Pointer grabs or crossing nested windows can produce duplicate platform events. |
| [Winit event-loop reuse](../lime/native/flight/desktop-window/winit-reuse-event-loop.patch) · `flight-host-winit` | Recreating an event loop for a second sequential window lifetime can fail on platforms that allow only one. Reuse the idle creator-thread event loop. | Open, close and recreate windows in two successive application lifetimes on the same thread. Add a rejected foreign-thread call and pump the second window. | Creator-thread affinity and shutdown rules vary by platform. Do not retain closed application state in the reused loop. |
| [Multiple native windows](../lime/native/flight/desktop-window/multiple-native-windows.patch) · `flight-host-sdl`, `flight-host-winit` | Window-local pumps and state can misroute events or close all windows. Multiplex events by native window ID and keep lifetime, rendering and decorations per window. | Open two windows, resize and close one, and check callbacks, rendering and decorations independently. Then create a third after the first closes. | Ownership changes are broad. Test window ID reuse, reentrancy and final shutdown on both hosts. |
| [Native preedit selection](../lime/native/flight/desktop-keyboard/ime-ranges.patch) · `flight-host-sdl`, `flight-host-winit` | A committed-text callback cannot represent composition or selection. Add preedit callbacks and convert UTF-8 byte cursors to character ranges where needed. | Send preedit text containing CJK, an emoji and combining characters. Check valid ranges, missing cursors, invalid byte offsets and a distinct commit event. | Languages and platforms count offsets differently. Consumers need the documented unit and sentinel. |
| [Native file drops](../lime/native/flight/desktop-window/drop-files.patch) · `flight-host-sdl`, `flight-host-winit` | Window event consumers cannot receive platform file drops. Route dropped paths to subscribers on the receiving window. | Inject a drop containing spaces and Unicode into the second window. Verify path, target, unsubscribe and delivery after the first window closes. | Non-UTF-8 paths and delayed events for destroyed windows need explicit treatment. |
| [Window focus and presentation notifications](../lime/native/flight/desktop-window/window-notifications.patch) · `flight-host-sdl`, `flight-host-winit` | Consumers miss lifecycle events and cannot distinguish actual focus from stale state. Expose native notifications and report presentation-related events at the draw boundary. | Trigger focus, expose, move, minimize and restore on two windows. Test callback order and that presentation signals occur after the corresponding frame. | Some platforms report duplicate notifications. Guard reentrant callbacks and preserve ordering. |
| [Winit display modes](../lime/native/flight/desktop-display/window-modes.patch) · `flight-host-winit` | Consumers cannot enumerate real monitor modes or request an exclusive mode. Return monitor modes and choose a supported resolution and refresh rate. | Use a deterministic monitor-mode fixture with equal resolutions and several refresh rates. Exercise requested mode, unavailable mode and fullscreen state on exit. | Exclusive mode support varies by platform. Do not report a synthetic mode as selected. |
| [SDL screen saver by default](../lime/native/flight/desktop-display/sdl-allow-screensaver.patch) · `flight-host-sdl` | SDL video init disables the screen saver unless `SDL_HINT_VIDEO_ALLOW_SCREENSAVER` is set. The first keep-awake hold then records it as disabled, so the last release never enables it again, and an app with no hold still keeps the display awake. Set the hint before SDL init, unless the application already chose, so holds own the switch as they do on Winit. Since afc19e5d it no longer sets the hint: the caller that starts SDL video re-enables the screen saver right after, unless video was already running or the application chose through the hint. The hint broke windowless X11 video (the SDL service host in a Winit process): its first clipboard read timed out, after which SDL owned the selection with empty text (`PublicClipboardProbe` on Winit, HL and hxcpp). Forcing the hint off in the reading process alone made it pass; the mechanism inside SDL's X11 driver is not identified. | Create a host, acquire keep-awake, release it, and assert `SDL_ScreenSaverEnabled` is true. Assert it is also true with no hold. | An application that wants SDL's old default sets the hint or holds keep-awake. |
| [Winit X11 visibility and placement](../lime/native/flight/desktop-window/winit-x11-notices.patch) · `flight-host-winit` | Winit alone does not expose the X11 events needed for visibility, exposure and placement, and transient reparenting can look like hiding. Observe the filtered X11 window lifecycle. | Use an X11 test WM setup to reparent, hide, expose, move and remap a window. Assert real notifications and no visibility transition for transient reparenting. | Display connection and event subscriptions must close correctly. Xwayland and compositor behavior differ. |

---

## 2026-11-16: Flight 0.6.0 non-render migration audit

Compared full-history Flight baseline
`6de435ab867777a9945c7400458686ff046df9b9` with fetched HEAD
`e2771783be94ae973295d77cd3c178b5df74ca2d`. HEAD is **past**
`81d74a4f0bd8b92891929059e70cbc106502ee50`; both historical commits resolve.
This is the Rust-extern migration, not merely the September API adjustment.
The generated producer is Flight `49c510e875461a9235b24ee846015ec1b47acd2a`
plus three producer patches recorded in `generated/externs/provenance.json`.
The dependency checkout was clean. No fixture was captured or modified.

The user selected **pin first, then port**, with HashLink replacing interp as
the primary 0.6.0 compare host. The selected legacy pin is
`d08b491294ac3717e908db471686c5155999aefb`, with known filesystem failures
and a later harness abort; see flight-stack.md for execution coverage. Builder3
owns HL bring-up; integration owns pin verification; builder2 owns render/Signals
mapping, remaining non-render gap asks and the joint port order. This audit does not authorize adapter port commits.

### Facade replacements and adapter consumers

Baseline paths below mean `generated/flight/<module>.hx`; HEAD paths mean
`generated/externs/flight/<module>.hx`. Counts are public function names, not
claims of runtime equivalence. Searches covered all generated HEAD modules to
check whether missing operations had simply moved to another module.

| Old facade | HEAD replacement | Adapter consumers and migration verdict |
| --- | --- | --- |
| `FileSystem` (40 functions) | Gone; no public file-I/O/path facade found | `filesystem/File.hx`, `FileStream.hx`, `net/FileReference.hx`, `FileReferenceList.hx`. Upstream capability gap, not an import rename. The `sys.FileSystem` import in `text/Font.hx` is Haxe's standard library, not this facade. |
| `Net` (1) | Gone; `sendNetRequest` absent throughout generated externs | `net/URLLoader.hx`, `URLStream.hx`. Upstream HTTP transport gap. `Socket.hx` uses the separate old Socket/host APIs, so the Net count does not cover the entire network port. |
| `Loader` (15) | Gone; resource-queue operations absent | No direct `flight.Loader` call in `src/`. OpenFL `display/Loader.hx` instead uses `flight.Image` resource references and registered `IDisplayObjectLoader`s. Restoring a Flight queue alone will not implement OpenFL image decode/content construction. |
| `Audio` (34) | Module-level `flight.Audio` functions; 19 same names, 15 missing | `media/Sound.hx`. Metadata/disposal remains; sample construction, MIME sniffing, async load/decode and embedded-reference creation are missing. New buffer/channel-copy helpers are partial building blocks, not a complete load replacement. Old `Media` playback facade is also absent; `SoundChannel`/`SoundMixer` need a separate playback seam. |
| `Input` (35) | Module-level `flight.Input` functions; 29 same names, 6 missing | `ui/GameInput.hx`, `Multitouch.hx`. Attach calls now require a leading `HostInputIngressCapability`; manager/state results are `Dynamic`. Old manager signal fields and native-host attachment cannot be inferred from these signatures. |
| `Interaction` (66) | Gone; no replacement for node hit testing/focus/event routing found | `display/DisplayObject.hx`, `Graphics.hx`, `InteractiveObject.hx`, `SimpleButton.hx`. Upstream node interaction/focus/hit-test gap. |
| `Application` (81) | Gone; no replacement window/application lifecycle facade found | `desktop/NativeApplication.hx`, `display/NativeWindow.hx`, `Window.hx`, `system/System.hx`. Upstream host/window/lifecycle gap, including the old device-transform operation used through `Sdk`. |
| `Geometry` (380) | Module-level `flight.Geometry`; 355 exact-name survivors, 25 case-renamed functions | `geom/Point.hx`, `Rectangle.hx`, `Matrix.hx`, `Vector3D.hx`, `Matrix3D.hx`, plus rectangle factories in `DisplayObject`/`Graphics`. Most operations have an identifiable replacement, but structural `*Like` inputs become nominal native handles; this requires marshalling and lifetime design, not casts. |
| `Sdk` | Gone; import individual function modules | Wildcard imports in `display/BitmapData.hx` and `Window.hx`. Deliberate API migration; no need to restore a mega-facade. Missing operations behind those imports still need individual upstream replacements. |
| `types` / `_internal` | `flight.<Type>` aliases for a subset; `_hl`, `_cpp`, `_js` implementations | Old `flight.types.*`, `_Promise`, `_UInt8Array`, `_Float32Array`, `_Runtime`/entity infrastructure are gone. Some types such as Vector2/Matrix4 have root aliases; FileStat/NetRequest/ApplicationWindow and the old host/async contracts do not. Root type aliases do not preserve structural assignment or Haxe-GC ownership. |

### Meaning changes and checks the compiler cannot supply

- **Lifetime and ownership:** HEAD README explicitly requires a matching release
  function for native allocations. `freeVector2`, `freeMatrix`, `freeMatrix4`,
  `freeQuaternion`, etc. are new public operations. Old geometry wrappers pass
  `this`/ordinary OpenFL objects as structural outputs and rely on Haxe GC;
  Matrix3D creates temporary handles for many operations. A port must distinguish
  owned results, borrowed parameters, output aliases, and temporaries. A cast or
  copying a pointer into a cloned OpenFL object does not establish safe ownership.
- **Precision:** native `_cpp/Vector2.hx` exposes `Single` fields and native
  geometry calls use `Single`, whereas old Point/Matrix fields are Haxe `Float`.
  The root function surface still says `Float`, so narrowing is easy to miss.
  Run unchanged geometry fixtures on HL and cpp before claiming parity; this
  source audit does not assert which values differ.
- **Output aliasing and argument order:** `Point.normalize` and many Matrix and
  Vector3D methods pass the same value as output and input. `Matrix.concat`
  deliberately uses `multiplyMatrix(this, m, this)`. Point interpolation uses
  `(output, pt2, pt1, f)` to preserve OpenFL's endpoint convention. The new
  signatures retain these same-typed argument positions; extern declarations
  alone cannot prove in-place alias safety or the producer's multiplication and
  interpolation semantics. These remain mandatory fixture checks.
- **Factory defaults are no longer implicit:** old `createMatrix()` supplied
  identity defaults; HEAD requires all six components. Old `createQuaternion()`
  supplied `(0,0,0,1)`; HEAD requires all four. Old `createRectangle()` and vector
  factories similarly accepted omitted coordinates. Explicitly preserve OpenFL
  defaults in the adapter rather than substituting all-zero values.
- **Matrix creation split:** old `createMatrix4(optional 16 values)` is now
  `createMatrix4()` or `createMatrix4FromValues(16 values)`; Matrix3 has the same
  split. Check Matrix3D rawData ordering and fresh-object behavior. HEAD also
  makes `compareTranslation`, near-equality tolerance, Euler order, transform
  defaults, Vector4 `w`, and rotation pivot arguments explicit. A nullable pivot
  in JS is a native handle argument on HL/cpp, so null representation needs a
  supported contract.
- **Collections/callback ABI:** JS keeps logical arrays/options; native
  declarations sometimes add array lengths or callback function/context pairs.
  For example, `findAudioResourceReferenceByName` gains `referencesLen` natively;
  `selectAudioResourceUrl` gains a host capability, decoder registry and native
  count. Never mechanically shift same-typed integer arguments.
- **Audio defaults/return values:** `createAudioResource` now requires an explicit
  buffer; external reference creation accepts only `uri` (old basePath/mimeType/
  name arguments disappeared). Byte size and channel count return `Int` instead
  of `Float`. Async loading and decoded channel-data access have no replacement
  in this facade, so callback order/byte ownership cannot yet be validated.
- **Input ingress and subscriptions:** `attach*Input` now takes a host capability
  before manager/source/options. `connectInputStateToInputManager` returns an
  opaque `InputDisposer`, not `Void->Void`; freeing a handle must not be assumed
  to detach subscriptions. New `InputManager` wrappers expose `enabled` but no
  old onPointer/onGamepad signal fields. OpenFL's GameInput/Multitouch ordering
  needs a documented callback bridge before a port is viable.
- **Filesystem promise timing:** `File.__resolveFlight` requires `.then` to settle
  synchronously or throws `IllegalOperationError`. The dynamically assembled
  headless backend can compile despite renamed fields or changed ownership.
  `FileStream` uses generation guards and expects range `(offset, length)`, not
  `(start, end)`. These are concrete compatibility requirements for a future
  Flight file seam, not evidence of a reproduced regression in HEAD.
- **Network callback ordering:** URLLoader sends OPEN before requesting, then
  status events, decoded data and COMPLETE/error; URLStream emits final PROGRESS
  before COMPLETE. Both guard stale generations and defer callbacks on headless
  targets. `NetResponse.body` ownership/type and callback scheduling must be
  specified by the replacement transport; public Dynamic values will not catch
  such changes at compile time.

### Runtime evidence and historical failures

Installed Haxe 4.3.7, Neko 2.4.1 and Lime 8.3.2, and registered the clean Flight
checkout with `haxelib dev flight /tmp/builder-flight-hx`. At the exact HEAD above,
both commands exit 1 before scenario execution:

```sh
haxe test/harness/compare.hxml
haxe test/harness/compare-neko.hxml
```

Both report `Flight has no backend for this target; use cpp, hl, or JS with
flight_esm.` A dependency-only empty Main reproduces the same error; the rejection
is in `lib/flight_hx/Package.hx`, independently of any OpenFL source. Runtime rows
are **BLOCKED**, not zero passing/failing scenarios. The old filesystem mismatches
and later index-out-of-bounds report at `81d74a4f` remain historical/unreproduced:
this HEAD removes their backend before they can execute. Do not infer their cause
from the diagnostic text or re-capture their fixtures. Integration owns verification of the selected legacy pin; builder owns
its filesystem failures and post-style-sheet abort. On 0.6.0 HL is the chosen
replacement; restoring interp/Neko is not part of the agreed port.

The dated gap section in [flight-gaps.md](flight-gaps.md) specifies the missing
non-render seams. The symbol inventory below separates removals, case renames and
retained API changes; absence from Haxe bindings does not prove absence from the
Rust implementation.

### Non-render symbol inventory

This inventory is the baseline public function surface of the eight modules.
Case-only Geometry matches are mapped explicitly. All retained operations also
move from static class methods to imported module functions. New-only APIs are
listed where relevant above; matching a name does not certify behavior.

#### FileSystem

No same-name replacement in this facade:

- `appendTextFile`, `canAccessFile`, `copyFile`, `createFileSymlink`, `directoryExists`.
- `fileExists`, `findFiles`, `getFileBaseName`, `getFileDirectoryName`, `getFileExtensionName`.
- `getFilePermissions`, `getFileRealPath`, `getFileSystemPath`, `getFileSystemUsage`, `isAbsoluteFilePath`.
- `joinFilePath`, `makeDirectory`, `normalizeFilePath`, `openFileReadStream`, `openFileWriteStream`.
- `readBinaryFile`, `readBinaryFileRange`, `readDialogHandleBinaryFile`, `readDialogHandleTextFile`, `readDirectory`.
- `readDirectoryRecursive`, `readFileSymlink`, `readTextFile`, `removeDirectory`, `removeFile`.
- `renameFile`, `setFilePermissions`, `statFile`, `watchPath`, `writeBinaryFile`.
- `writeBinaryFileChunks`, `writeDialogHandleBinaryFile`, `writeDialogHandleTextFile`, `writeFileAtomic`, `writeTextFile`.

Adapter call sites (paths relative to `src/openfl/`; grep each function name
for every occurrence):

- `filesystem/File.hx`: `copyFile`, `getFileBaseName`, `getFileDirectoryName`, `getFileExtensionName`, `getFileSystemPath`, `joinFilePath`, `makeDirectory`, `readBinaryFile`, `readDirectory`, `readTextFile`, `removeDirectory`, `removeFile`, `statFile`, `writeBinaryFile`, `writeTextFile`.
- `filesystem/FileStream.hx`: `makeDirectory`, `readBinaryFile`, `readBinaryFileRange`, `writeBinaryFile`.
- `net/FileReference.hx`: `readDialogHandleBinaryFile`, `statFile`, `writeDialogHandleBinaryFile`, `writeDialogHandleTextFile`.
- `net/FileReferenceList.hx`: `statFile`.

#### Net

No same-name replacement in this facade:

- `sendNetRequest`.

Adapter call sites (paths relative to `src/openfl/`; grep each function name
for every occurrence):

- `net/URLLoader.hx`: `sendNetRequest`.
- `net/URLStream.hx`: `sendNetRequest`.

#### Loader

No same-name replacement in this facade:

- `cancelResourceLoad`, `createResourceLoader`, `disposeResourceLoader`, `enableResourceLoaderItemSignals`, `getResourceLoadBytes`.
- `getResourceLoadCounts`, `getResourceLoadItemStatus`, `getResourceLoadProgress`, `pauseResourceLoad`, `queueResourceLoad`.
- `resetResourceLoader`, `resumeResourceLoad`, `setResourceLoaderConcurrency`, `setResourceLoadPriority`, `startResourceLoad`.

No direct adapter call sites.

#### Audio

No same-name replacement in this facade:

- `createAudioResourceFromSamples`, `createEmbeddedAudioResourceReference`, `detectAudioMimeType`, `getAudioDecoder`, `getAudioDecoderMimeTypes`.
- `getAudioResourceChannelData`, `hasAudioDecoder`, `loadAudioResourceFromBase64`, `loadAudioResourceFromBlob`, `loadAudioResourceFromBytes`.
- `loadAudioResourceFromUrl`, `loadAudioResourceFromUrls`, `registerAudioDecoder`, `resolveAudioResourceReference`, `unregisterAudioDecoder`.

Same-name operations (JS declaration first; distinct native declaration after `/`):

| Function | Baseline signature | HEAD signature |
| --- | --- | --- |
| `canPlayAudioType` | `(mimeType:String):Bool` | `(hostAudioCodec:HostAudioCodecCapability, mimeType:String):Bool` |
| `cloneAudioResource` | `(resource:AudioResource):AudioResource` | `(resource:Dynamic):Dynamic` |
| `createAudioResource` | `(?buffer:flight._internal.dom.AudioBuffer):AudioResource` | `(buffer:Null<Dynamic>):Dynamic` / `(buffer:Dynamic):Dynamic` |
| `createAudioResourceFailure` | `(cause:flight._internal._Any):AudioResourceFailure` | `(cause:Unknown):Dynamic` |
| `createExternalAudioResourceReference` | `(uri:String, ?basePath:Null<String>, ?mimeType:Null<String>, ?name:Null<String>):ExternalAudioResourceReference` | `(uri:String):Dynamic` |
| `disposeAudioResource` | `(resource:AudioResource):Void` | `(resource:Dynamic):Void` |
| `explainAudioResourceReferenceResolution` | `(ref:AudioResourceReference):AudioResourceReferenceResolutionExplanation` | `(reference:AudioResourceReference):AudioResourceReferenceResolutionExplanation` |
| `findAudioResourceReferenceByName` | `(references:Array<AudioResourceReference>, name:String):Null<AudioResourceReference>` | `(references:Dynamic, name:String):Null<AudioResourceReference>` / `(references:Dynamic, referencesLen:Int, name:String):AudioResourceReference` |
| `getAudioMimeTypeEssence` | `(mimeType:String):String` | `(mimeType:String):String` |
| `getAudioMimeTypeParameter` | `(mimeType:String, name:String):Null<String>` | `(mimeType:String, name:String):Null<String>` / `(mimeType:String, name:String):String` |
| `getAudioResourceByteSize` | `(resource:AudioResource):Float` | `(resource:Dynamic):Int` |
| `getAudioResourceChannelCount` | `(resource:AudioResource):Float` | `(resource:Dynamic):Int` |
| `getAudioResourceDuration` | `(resource:AudioResource):Float` | `(resource:Dynamic):Float` |
| `getAudioResourceSampleRate` | `(resource:AudioResource):Float` | `(resource:Dynamic):Float` |
| `hasAudioResourceBuffer` | `(resource:AudioResource):Bool` | `(resource:Dynamic):Bool` |
| `inferAudioMimeType` | `(url:String):Null<String>` | `(url:String):Null<String>` / `(url:String):String` |
| `isAudioResourceEmpty` | `(resource:AudioResource):Bool` | `(resource:Dynamic):Bool` |
| `resetFailedAudioResourceReference` | `(ref:AudioResourceReference):Bool` | `(reference:AudioResourceReference):Bool` |
| `selectAudioResourceUrl` | `(sources:Array<AudioResourceUrl>):Null<String>` | `(hostAudioCodec:HostAudioCodecCapability, sources:Dynamic, decoders:Null<AudioDecoderRegistry>):Null<String>` / `(hostAudioCodec:HostAudioCodecCapability, sources:Dynamic, sourcesLen:Int, decoders:AudioDecoderRegistry):String` |

Adapter call sites (paths relative to `src/openfl/`; grep each function name
for every occurrence):

- `media/Sound.hx`: `createAudioResource`, `createAudioResourceFromSamples`, `createEmbeddedAudioResourceReference`, `createExternalAudioResourceReference`, `detectAudioMimeType`, `disposeAudioResource`, `getAudioResourceByteSize`, `getAudioResourceDuration`, `loadAudioResourceFromBytes`, `loadAudioResourceFromUrl`.

#### Input

No same-name replacement in this facade:

- `getCoalescedInputPointerEvents`, `getKeyCodeFromDomKeyboardEvent`, `getKeyModifierFromDomKeyboardEvent`, `getMouseWheelModeFromDomWheelEvent`, `releaseInputPointerCapture`.
- `setInputPointerCapture`.

Same-name operations (JS declaration first; distinct native declaration after `/`):

| Function | Baseline signature | HEAD signature |
| --- | --- | --- |
| `applyGamepadAxisDeadZone` | `(value:Float, deadZone:Float):Float` | `(value:Float, deadZone:Float):Float` |
| `applyGamepadStickDeadZone` | `(out:{ var x:Float; var y:Float; }, x:Float, y:Float, deadZone:Float):Void` | `(out:GamepadStickOutput, x:Float, y:Float, deadZone:Float):Void` |
| `attachGamepadInput` | `(manager:InputManager, source:InputIngressSource, ?options:AttachInputOptions):Void` | `(hostInputIngress:HostInputIngressCapability, manager:Dynamic, source:InputIngressSource, options:Null<AttachInputOptions>):Void` / `(hostInputIngress:HostInputIngressCapability, manager:Dynamic, source:InputIngressSource, options:AttachInputOptions):Void` |
| `attachKeyboardInput` | `(manager:InputManager, source:InputIngressSource, ?options:AttachInputOptions):Void` | `(hostInputIngress:HostInputIngressCapability, manager:Dynamic, source:InputIngressSource, options:Null<AttachInputOptions>):Void` / `(hostInputIngress:HostInputIngressCapability, manager:Dynamic, source:InputIngressSource, options:AttachInputOptions):Void` |
| `attachPointerInput` | `(manager:InputManager, source:InputIngressSource, ?options:AttachInputOptions):Void` | `(hostInputIngress:HostInputIngressCapability, manager:Dynamic, source:InputIngressSource, options:Null<AttachInputOptions>):Void` / `(hostInputIngress:HostInputIngressCapability, manager:Dynamic, source:InputIngressSource, options:AttachInputOptions):Void` |
| `attachRelativePointerInput` | `(manager:InputManager, source:InputIngressSource, ?options:AttachInputOptions):Void` | `(hostInputIngress:HostInputIngressCapability, manager:Dynamic, source:InputIngressSource, options:Null<AttachInputOptions>):Void` / `(hostInputIngress:HostInputIngressCapability, manager:Dynamic, source:InputIngressSource, options:AttachInputOptions):Void` |
| `attachTextInput` | `(manager:InputManager, source:InputIngressSource, ?options:AttachInputOptions):Void` | `(hostInputIngress:HostInputIngressCapability, manager:Dynamic, source:InputIngressSource, options:Null<AttachInputOptions>):Void` / `(hostInputIngress:HostInputIngressCapability, manager:Dynamic, source:InputIngressSource, options:AttachInputOptions):Void` |
| `attachWheelInput` | `(manager:InputManager, source:InputIngressSource, ?options:AttachInputOptions):Void` | `(hostInputIngress:HostInputIngressCapability, manager:Dynamic, source:InputIngressSource, options:Null<AttachInputOptions>):Void` / `(hostInputIngress:HostInputIngressCapability, manager:Dynamic, source:InputIngressSource, options:AttachInputOptions):Void` |
| `connectInputStateToInputManager` | `(state:InputState, manager:InputManager):Void->Void` | `(state:Dynamic, manager:Dynamic):InputDisposer` |
| `createInputKeyRepeatTimer` | `(options:InputKeyRepeatOptions):InputKeyRepeatTimer` | `(options:InputKeyRepeatOptions):Dynamic` |
| `createInputManager` | `():InputManager` | `():Dynamic` |
| `createInputState` | `():InputState` | `():Dynamic` |
| `detachGamepadInput` | `(manager:InputManager, source:InputIngressSource):Void` | `(manager:Dynamic, source:InputIngressSource):Void` |
| `detachKeyboardInput` | `(manager:InputManager, source:InputIngressSource):Void` | `(manager:Dynamic, source:InputIngressSource):Void` |
| `detachPointerInput` | `(manager:InputManager, source:InputIngressSource):Void` | `(manager:Dynamic, source:InputIngressSource):Void` |
| `detachRelativePointerInput` | `(manager:InputManager, source:InputIngressSource):Void` | `(manager:Dynamic, source:InputIngressSource):Void` |
| `detachTextInput` | `(manager:InputManager, source:InputIngressSource):Void` | `(manager:Dynamic, source:InputIngressSource):Void` |
| `detachWheelInput` | `(manager:InputManager, source:InputIngressSource):Void` | `(manager:Dynamic, source:InputIngressSource):Void` |
| `endInputStateFrame` | `(state:InputState):Void` | `(state:Dynamic):Void` |
| `getGamepadAxisName` | `(mapping:GamepadMappingKind, index:Float):Null<GamepadAxisKind>` | `(mapping:Dynamic, index:Int):Null<Dynamic>` / `(mapping:flight.GamepadMapping, index:Int):Int` |
| `getGamepadButtonName` | `(mapping:GamepadMappingKind, index:Float):Null<GamepadButtonKind>` | `(mapping:Dynamic, index:Int):Null<Dynamic>` / `(mapping:flight.GamepadMapping, index:Int):Int` |
| `getInputGamepadAxis` | `(state:InputState, gamepad:Float, axis:Float):Float` | `(state:Dynamic, gamepad:Int, axis:Int):Float` |
| `isInputGamepadButtonDown` | `(state:InputState, gamepad:Float, button:Float):Bool` | `(state:Dynamic, gamepad:Int, button:Int):Bool` |
| `isInputKeyDown` | `(state:InputState, keyCode:Float):Bool` | `(state:Dynamic, keyCode:Int):Bool` |
| `isInputPointerButtonDown` | `(state:InputState, pointerId:Float, button:Float):Bool` | `(state:Dynamic, pointerId:Int, button:Int):Bool` |
| `wasInputGamepadButtonPressed` | `(state:InputState, gamepad:Float, button:Float):Bool` | `(state:Dynamic, gamepad:Int, button:Int):Bool` |
| `wasInputGamepadButtonReleased` | `(state:InputState, gamepad:Float, button:Float):Bool` | `(state:Dynamic, gamepad:Int, button:Int):Bool` |
| `wasInputKeyPressed` | `(state:InputState, keyCode:Float):Bool` | `(state:Dynamic, keyCode:Int):Bool` |
| `wasInputKeyReleased` | `(state:InputState, keyCode:Float):Bool` | `(state:Dynamic, keyCode:Int):Bool` |

Adapter call sites (paths relative to `src/openfl/`; grep each function name
for every occurrence):

- `ui/GameInput.hx`: `attachGamepadInput`, `createInputManager`.
- `ui/Multitouch.hx`: `attachPointerInput`, `createInputManager`.

#### Interaction

No same-name replacement in this facade:

- `captureInteractionPointer`, `clearFocus`, `connectFocusNavigation`, `connectInputToInteraction`, `connectInteractionSignal`.
- `containsNode2D`, `createFocusManager`, `createInteractionManager`, `createNodeInteractionState`, `describeGraphHit`.
- `disableInteractionGuards`, `disconnectInteractionSignal`, `dispatchInteractionContextMenu`, `dispatchInteractionKeyDown`, `dispatchInteractionKeyUp`.
- `dispatchInteractionPointerCancel`, `dispatchInteractionPointerDown`, `dispatchInteractionPointerMove`, `dispatchInteractionPointerUp`, `dispatchInteractionWheel`.
- `enableInteractionGuards`, `enableInteractionSignals`, `enableNodeInteractionState`, `explainInteractionHitEligibility`, `findGraphHitTarget`.
- `findGraphHitTargetPrecise`, `findGraphHitTargets`, `findGraphHitTargetsPrecise`, `findSpatialInteractionTarget`, `focusNextNode`.
- `focusNodeInDirection`, `focusPreviousNode`, `getFocusedNode`, `getFocusOrder`, `getInteractionSignals`.
- `getNode2DOverlapRectangle`, `getNodeCursor`, `getNodeHitArea`, `getNodeInteractionState`, `getNodeTabIndex`.
- `hitTestAreaQuery`, `hitTestAreaQueryCircle`, `hitTestGraphLocalBounds`, `hitTestGraphPoint`, `hitTestGraphPointPrecise`.
- `hitTestNode2Ds`, `hitTestNode2DsShape`, `hitTestNodeRegion`, `isNodeFocusable`, `isNodeFocused`.
- `isNodeHitTestEnabled`, `refreshInteractionSpatialIndex`, `registerDefaultHitTests`, `registerHitTest`, `registerHitTestPrecise`.
- `registerShapeHitTest`, `registerSpriteHitTest`, `registerTextHitTest`, `releaseInteractionPointer`, `setFocusedNode`.
- `setInteractionConnectGuard`, `setNodeCursor`, `setNodeFocusable`, `setNodeHitArea`, `setNodeHitTestEnabled`.
- `setNodeTabIndex`.

Adapter call sites (paths relative to `src/openfl/`; grep each function name
for every occurrence):

- `display/DisplayObject.hx`: `getNode2DOverlapRectangle`.
- `display/Graphics.hx`: `hitTestNodeRegion`, `registerDefaultHitTests`, `registerShapeHitTest`.
- `display/InteractiveObject.hx`: `setNodeFocusable`, `setNodeHitTestEnabled`, `setNodeTabIndex`.
- `display/SimpleButton.hx`: `enableInteractionSignals`, `setNodeCursor`, `setNodeFocusable`, `setNodeHitArea`.

#### Application

No same-name replacement in this facade:

- `attachApplicationExit`, `attachApplicationLifecycle`, `attachApplicationRenderView`, `attachWindow`, `attachWindowClose`.
- `attachWindowDropFile`, `attachWindowFocus`, `attachWindowFullscreen`, `attachWindowMove`, `attachWindowOrientation`.
- `attachWindowRenderContext`, `attachWindowRenderState`, `attachWindowResize`, `attachWindowVisibility`, `centerWindow`.
- `closeWindow`, `computeWindowDeviceTransform`, `createApplication`, `createApplicationRenderView`, `createApplicationWindow`.
- `detachApplicationExit`, `detachApplicationRenderView`, `detachWindowClose`, `detachWindowDropFile`, `detachWindowFocus`.
- `detachWindowFullscreen`, `detachWindowMove`, `detachWindowOrientation`, `detachWindowRenderContext`, `detachWindowRenderState`.
- `detachWindowResize`, `detachWindowVisibility`, `disposeApplication`, `disposeApplicationWindow`, `enableApplicationLifecycleSignals`.
- `exitApplicationFullscreen`, `exitApplicationPointerLock`, `flashWindowFrame`, `focusWindow`, `forEachApplicationWindow`.
- `getApplicationFrameRate`, `getApplicationMainWindow`, `getApplicationWindows`, `getWindowBounds`, `hideWindow`.
- `isApplicationRunning`, `lockApplicationPointer`, `maximizeWindow`, `minimizeWindow`, `openWindow`.
- `pauseApplicationLoop`, `prepareElementForInput`, `registerApplicationWindow`, `requestApplicationFullscreen`, `requestWindowAttention`.
- `requestWindowClose`, `restoreWindow`, `resumeApplicationLoop`, `setApplicationMainWindow`, `setWindowAlwaysOnTop`.
- `setWindowContentProtection`, `setWindowFullscreen`, `setWindowHasShadow`, `setWindowIcon`, `setWindowMaximumSize`.
- `setWindowMenuBarVisible`, `setWindowMinimumSize`, `setWindowOpacity`, `setWindowParent`, `setWindowPosition`.
- `setWindowProgress`, `setWindowResizable`, `setWindowSize`, `setWindowSkipTaskbar`, `setWindowTitle`.
- `showWindow`, `startApplicationLoop`, `stepApplicationLoop`, `stopApplicationLoop`, `synchronizeApplicationRenderView`.
- `unregisterApplicationWindow`.

Adapter call sites (paths relative to `src/openfl/`; grep each function name
for every occurrence):

- `desktop/NativeApplication.hx`: `createApplication`, `enableApplicationLifecycleSignals`.
- `display/NativeWindow.hx`: `closeWindow`, `createApplicationWindow`, `disposeApplicationWindow`, `focusWindow`, `hideWindow`, `maximizeWindow`, `minimizeWindow`, `openWindow`, `registerApplicationWindow`, `restoreWindow`, `setApplicationMainWindow`, `setWindowMaximumSize`, `setWindowMinimumSize`, `setWindowParent`, `setWindowPosition`, `setWindowSize`, `setWindowTitle`, `showWindow`, `unregisterApplicationWindow`.
- `display/Window.hx`: `attachWindow`, `closeWindow`, `createApplicationWindow`, `disposeApplicationWindow`, `focusWindow`, `hideWindow`, `maximizeWindow`, `minimizeWindow`, `openWindow`, `restoreWindow`, `setWindowFullscreen`, `setWindowPosition`, `setWindowSize`, `setWindowTitle`, `showWindow`.
- `system/System.hx`: `pauseApplicationLoop`, `resumeApplicationLoop`.

#### Geometry

| Baseline name | HEAD name |
| --- | --- |
| `composeMatrix4FromTransform3D` | `composeMatrix4FromTransform3d` |
| `containsRectanglePointXY` | `containsRectanglePointXy` |
| `createMatrix4From2D` | `createMatrix4From2d` |
| `createRay3D` | `createRay3d` |
| `createTransform2D` | `createTransform2d` |
| `createTransform3D` | `createTransform3d` |
| `decomposeMatrix4ToTransform3D` | `decomposeMatrix4ToTransform3d` |
| `decomposeMatrixToTransform2D` | `decomposeMatrixToTransform2d` |
| `getClosestPointBetweenRay3Ds` | `getClosestPointBetweenRay3ds` |
| `getClosestPointOnRay3D` | `getClosestPointOnRay3d` |
| `getRay3DPointAt` | `getRay3dPointAt` |
| `intersectRay3DAabb` | `intersectRay3dAabb` |
| `intersectRay3DCapsule` | `intersectRay3dCapsule` |
| `intersectRay3DObb` | `intersectRay3dObb` |
| `intersectRay3DPlane` | `intersectRay3dPlane` |
| `intersectRay3DSphere` | `intersectRay3dSphere` |
| `intersectRay3DTriangle` | `intersectRay3dTriangle` |
| `inverseMatrixTransformPointXY` | `inverseMatrixTransformPointXy` |
| `inverseMatrixTransformVectorXY` | `inverseMatrixTransformVectorXy` |
| `matrixTransformPointXY` | `matrixTransformPointXy` |
| `matrixTransformVectorXY` | `matrixTransformVectorXy` |
| `setMatrix4From2D` | `setMatrix4From2d` |
| `setRay3D` | `setRay3d` |
| `transformRay3DByMatrix4` | `transformRay3dByMatrix4` |
| `translateMatrixByVectorXY` | `translateMatrixByVectorXy` |

Adapter call sites (paths relative to `src/openfl/`; grep each function name
for every occurrence):

- `display/DisplayObject.hx`: `createRectangle`.
- `display/Graphics.hx`: `createRectangle`.
- `geom/Matrix.hx`: `copyMatrix`, `copyMatrixColumnFromVector3`, `copyMatrixColumnToVector3`, `copyMatrixRowFromVector3`, `copyMatrixRowToVector3`, `equalsMatrix`, `inverseMatrix`, `inverseMatrixTransformPoint`, `matrixTransformPoint`, `matrixTransformVector`, `multiplyMatrix`, `rotateMatrix`, `scaleMatrix`, `setGradientTransformMatrix`, `setMatrix`, `setMatrixIdentity`, `setTransformMatrix`, `translateMatrix`, `translateMatrixByVectorXY`.
- `geom/Matrix3D.hx`: `appendMatrix4`, `appendRotationMatrix4`, `appendScaleMatrix4`, `appendTranslationMatrix4`, `composeMatrix4`, `copyMatrix4ColumnFromVector4`, `copyMatrix4ColumnToVector4`, `copyMatrix4RowFromVector4`, `copyMatrix4RowToVector4`, `createMatrix4`, `createMatrix4From2D`, `createQuaternion`, `decomposeMatrix4`, `getMatrix4Determinant`, `getMatrix4Element`, `getMatrix4Position`, `interpolateMatrix4`, `inverseMatrix4`, `matrix4TransformPoint`, `matrix4TransformVector`, `prependMatrix4`, `prependRotationMatrix4`, `prependScaleMatrix4`, `prependTranslationMatrix4`, `rotateMatrix4`, `setMatrix4Element`, `setMatrix4Position`, `setOrthographicMatrix4`, `setQuaternion`, `setQuaternionFromAxisAngle`, `setQuaternionFromEuler`, `transposeMatrix4`.
- `geom/Point.hx`: `addVector2`, `copyVector2`, `equalsVector2`, `getVector2Distance`, `getVector2Length`, `interpolateVector2`, `offsetVector2`, `scaleVector2ToLength`, `setVector2`, `setVector2FromPolar`, `subtractVector2`.
- `geom/Rectangle.hx`: `computeRectangleIntersection`, `containsRectanglePointXY`, `copyRectangle`, `enclosesRectangle`, `equalsRectangle`, `getRectangleBottom`, `getRectangleBottomRight`, `getRectangleLeft`, `getRectangleRight`, `getRectangleSize`, `getRectangleTop`, `getRectangleTopLeft`, `inflateRectangle`, `intersectsRectangle`, `matrixTransformRectangle`, `mergeRectangle`, `offsetRectangle`, `offsetRectangleByPoint`, `setEmptyRectangle`, `setRectangle`, `setRectangleBottom`, `setRectangleBottomRight`, `setRectangleLeft`, `setRectangleRight`, `setRectangleSize`, `setRectangleTop`, `setRectangleTopLeft`.
- `geom/Vector3D.hx`: `addVector3`, `copyVector3`, `copyVector4`, `crossVector3`, `getVector3Distance`, `getVector3Dot`, `getVector3Length`, `getVector3LengthSquared`, `nearEqualsVector3`, `negateVector3`, `normalizeVector3`, `projectVector4`, `scaleVector3`, `setVector3`, `setVector4`, `subtractVector3`.


---

## Signals: mutation-safe iteration during emit

**Status:** open

Flight's `emitSignal` iterates the live slots array. Adding or removing a slot during
emission modifies the array being iterated, producing index-dependent behavior that
differs from OpenFL's `DispatchIterator` semantics. OpenFL guarantees: a listener added
during dispatch does not fire in the current emission; a listener removed during dispatch
is skipped even if it has not yet been visited; nested emission gets its own iteration
frame.

**What's needed:** a snapshot-dispatch mode or connection-record model that isolates each
emission frame from concurrent mutation. This is not OpenFL-specific — any consumer
using signals for event dispatch needs predictable mutation behavior.

**Current workaround:** openfl-flight will implement its own dispatch iteration over
Flight signal storage. If Flight provides this, the adapter code can be removed.

**Source:** agents/packages/events.md — "Signal mutation requirement"

---

## Geometry: inverse matrix determinant threshold

**Status:** workaround

Flight's `inverseMatrix4` rejects determinants below 1e-6. OpenFL uses 1e-11, accepting
near-singular matrices that Flight refuses. The openfl-flight Matrix3D preserves the
OpenFL precheck, but the underlying Flight call may still reject matrices that OpenFL
would invert successfully.

**What's needed:** either a configurable threshold parameter on `inverseMatrix4`, or a
lower default threshold matching the 1e-11 convention.

**Current workaround:** Matrix3D does its own determinant check before calling Flight.

**Source:** agents/packages/geom.md — "Inverse matrix determinant threshold"

---

## Geometry: perspective projection builder

**Status:** open

Flight has no equivalent to OpenFL's perspective projection from `fieldOfView` /
`focalLength`. OpenFL's `PerspectiveProjection` constructs a projection matrix from
these parameters directly; Flight requires manual `rawData` manipulation.

**What's needed:** a `createPerspectiveProjection(fieldOfView, focalLength, ...)` or
similar in the Geometry module.

**Current workaround:** PerspectiveProjection retains direct rawData manipulation from
the OpenFL 9.5.2 source.

**Source:** agents/packages/geom.md — "Focal projection builder"

---

## Geometry: negative-scale decomposition axis convention

**Status:** workaround

Flight assigns reflections (negative scale from matrix decomposition) to the X axis.
OpenFL assigns them to the Z axis. This affects `Matrix3D.decompose()` results.

**What's needed:** either a convention parameter on the decompose function, or alignment
with the Flash/OpenFL Z-axis convention.

**Current workaround:** Matrix3D adapter remaps the decomposition output.

**Source:** agents/packages/geom.md — "Negative-scale decomposition axis"

---

## Interaction: pre-dispatch ingress hook

**Status:** open

OpenFL needs to intercept resolved interaction events (hit target, pointer state)
*before* Flight's own per-node signal bubble loop runs, in order to construct OpenFL
event objects and run the three-phase OpenFL router instead of Flight's bubble-only
traversal.

**What's needed:** an observer/hook point in InteractionManager that fires exactly once
after target resolution and before per-node signal fan-out. Alternatively, a way to
disable Flight's own bubble traversal for specific interaction types so the OpenFL
router can own the full dispatch.

**Current workaround:** TBD — likely a root-level interaction slot, which sees events
only after Flight's own traversal (wrong ordering). Builder's events.md recommends
against this as a permanent solution.

**Source:** agents/packages/events.md — "Native interaction ingress"

---

## Input: dynamic preventDefault support

**Status:** open

Flight's DOM input attachment helpers call `preventDefault()` by attachment policy
(before dispatch), not dynamically based on listener behavior. OpenFL listeners
expect to call `event.preventDefault()` during dispatch and have it reflected back
to the browser's native event.

**What's needed:** a way to defer the native `preventDefault()` decision until after
OpenFL listeners have run, or a callback-based policy that the openfl-flight bridge
can control.

**Current workaround:** none yet — this affects browser-target behavior only.

**Source:** agents/packages/events.md — "Defaults and interaction state"

---

## WGPU texture helpers

Flight edba4918 loops `generate_wgpu_mipmaps` over every array layer and copies whole compression
blocks, so the layered mipmap and compressed copy extent patches are retired.

The public resource probe samples all six BC1 faces at three mip levels and
checks raw cube mip generation on Winit. Its bytes match SDL GLX and EGL on
HashLink and hxcpp.
[Native Stage3D resource probe](../test/display-smoke/src/NativeStage3DWgpuResourcesProbe.hx)

### Added at d1878d01

| Patch | Problem | Upstream ask |
| --- | --- | --- |
| [WGPU naga IR](../lime/native/flight/desktop-filters/wgpu-glsl.patch) · `flight-ffi` | Reduced at d1878d01 to one Cargo line, because upstream's lockfile now carries the GLSL front end's crates. The ShaderFilter, display and Stage3D overlays pass naga IR (`ShaderSource::Naga`), which needs wgpu `naga-ir` and `glsl`. Writing that IR as WGSL through `glsl-to-wgsl` was tried and rejected: GLSL uniform `vec2` arrays get an 8-byte stride, which WGSL cannot express in uniform address space (`PublicDesktopStageProbe` on Winit failed shader validation). | Enable wgpu `naga-ir` in flight-ffi, or have `glsl-to-wgsl` emit std140 uniform layouts. |

## Desktop patches replaced in Flight 27d25647

| Removed patch | Flight commits | Integration |
| --- | --- | --- |
| `fullscreen-state` | `2447289ee`, `f260aa3fe`, `0bb7813b7` | Native window state and transitions with synchronous OpenFL window reads. |
| `text-input-rect` | `55b950b64`, `f260aa3fe`, `0bb7813b7` | Native IME candidate areas with Lime's rectangle-clear operation retained in the SDL adapter. |
| `ime-ranges` | `83f4065dc`, `55b950b64`, `d816a668b` | Composition ingress with selection converted from UTF-16 offsets to Lime's character indices. |
| `drop-files` | `0e6fb3ec3`, `c0822f938`, `d816a668b` | Target-bound native file-drop subscriptions with the existing OpenFL event queue. |
| `window-modes` | `2447289ee`, `0bb7813b7` | Native Winit mode listing and exclusive fullscreen with the adapter's nearest-mode selection. |
| `gl-vector-clip` | `a9fd063b6` (d1878d01) | Same array-buffer restore upstream. The SDL stencil request stays in our window overlay. |
| `render-proxy-kind-web` | `b79d70137` (d1878d01) | Upstream restores `sourceKind` when the adapter returns null or detaches. |
| `render-pass-cleanup-web` | `d3e9920fe` (d1878d01) | Upstream restores transforms and releases matrices, the batch and clips in `finally`; it also flushes the partial batch on a throw. |
| `shape-command-numbers` | `142d7c9ca6` (d1878d01) | Upstream exports `ShapeCommandNumbers` from the shape contract. |
| `sdl-close-requests` | `2bdce6319` (d1878d01) | Upstream asks close listeners once per pump batch when a vetoed last-window close also queues Quit, so the SDL quit hint is no longer needed. Pending gate: `NativeWindowCloseRequestProbe`. |
| `window-controls` (reduced) | `7ee50ed5a` (d1878d01) | The Winit cursor warp now uses the host input cursor-position capability. The patch keeps only the `platform_window` accessors. |

The [re-pin audit](flight-repin-27d2.md) covers the remaining host patches and
the probes for each replacement.

## SDL host: background events taken as they are sent (2026-12-21)

**retired** at Flight 4c413c7d, which takes the background events in an event watch. The patch is removed;
`app.ApplicationBackgroundTest` holds on HashLink.

- **Patch.** `lime/native/flight/desktop-window/sdl-background-watch.patch` (`flight-host-sdl`). The SDL host adds an SDL event
  watch for `SDL_EVENT_WILL_ENTER_BACKGROUND` and `SDL_EVENT_DID_ENTER_BACKGROUND`, as SDL documents for suspension,
  and its lifecycle state reads `Background` from the moment either is sent, before the queue is read.
  `DID_ENTER_FOREGROUND` clears it when the queue is pumped. Listeners still hear the change at the pump, as before.
  No OpenFL or Lime names.
- **Why.** Lime 8.4 sets its in-background flag from such a watch (#1337), so a frame under way when the
  application is sent to the background is not drawn (`app.ApplicationBackgroundTest`). The events in that test are
  sent during an update, after the pump, so reordering the pump could not satisfy it. lime-flight's loop reads the
  state (`openfl_desktop_window_query` kind 6) and skips the render.
- **Ask.** Take the background events in an event watch in Flight's SDL host, as the patch does.

## SDL host: a gamepad gone before its addition is read (2026-12-21)

**retired** at Flight 4c413c7d, which passes over a device SDL no longer lists. The patch is removed;
`ui.GamepadTest` passes 5/5 on HashLink.

- **Patch.** `lime/native/flight/desktop-gamepad/sdl-gamepad-vanished.patch` (`flight-host-sdl`). Before it opens a device
  named by `SDL_EVENT_GAMEPAD_ADDED` or `SDL_EVENT_JOYSTICK_ADDED`, the SDL window host and the gamepad service ask
  SDL whether it still lists the joystick (`SDL_GetJoysticks`), and pass over one it doesn't. Its removal follows in
  the same queue. No OpenFL or Lime names.
- **Why.** Opening a device that has already gone fails, and the host returned that failure from the whole pump, so
  `flight_pump_sdl_host` answered -1 and the application ended. A controller unplugged between two pumps does it,
  and so does Lime 8.4's `ui.GamepadTest`, which attaches and detaches a virtual gamepad within one test: whichever
  test ran next on a frame loop ended the run (HashLink and hxcpp alike). The pump also left no reason for
  `flight_explain_sdl_host_failure`.
- **Ask.** Skip, or report as a disconnect, a device addition SDL can no longer open, rather than failing the pump;
  and record the pump's failure where `flight_explain_sdl_host_failure` reads it.

## SDL3: WM_NAME in the locale's encoding (2026-12-21)

**declined** (2026-12-21): SDL keeps writing `WM_NAME` in the locale's encoding. Both patches and the desktop
build's crate-patch machinery (`[patch.crates-io]` from Cargo's cache) are removed at the 4c413c7d re-pin. Find an
SDL hxcpp window with `xdotool search --classname` (`WM_CLASS`, any locale), or with `--name` under `LC_ALL=C`, as
the [Lime harness README](../test/harness/lime/README.md) says.

- **Finding.** SDL 3.4.22 (`sdl3-src`, under `flight-host-sdl`) writes `WM_NAME` with
  `XmbTextListToTextProperty(..., XTextStyle, ...)`, so its type follows the process locale. An hxcpp
  application takes the environment's locale (`C.UTF-8` here) and its `WM_NAME` is typed `UTF-8`, which is not one
  of ICCCM's `STRING` or `COMPOUND_TEXT`. A HashLink application stays in the C locale and writes `STRING`. Stock
  Lime's SDL2 wrote `STRING` either way. `_NET_WM_NAME` is `UTF8_STRING` in all cases, so window managers show the
  title; tools that read only `WM_NAME`, such as `xdotool search --name`, find no hxcpp window.
- **Effect.** Integration's copy of the mouse-lock driver found the window with `xdotool search --name`, never found
  it on SDL hxcpp, and so moved no mouse: `LimeMouseLockProbe` reported no motion. With `LC_ALL=C`, or with
  `test/display-smoke/check-native-lime-mouse-lock.sh`, which finds the window with `xwininfo`, the probe passes on
  SDL hxcpp. The mouse lock itself works.
- **Ask.** SDL: write `WM_NAME` with `XStdICCTextStyle`, which gives `STRING` where the title allows it and
  `COMPOUND_TEXT` otherwise, as SDL2 did in effect.
- **Patch.** `lime/native/flight/desktop-window/sdl3-src-wm-name.patch` makes that one-line change in `sdl3-src` 3.4.22
  (review's ruling, 2026-12-21). The desktop build gives Cargo the patched crate through `[patch.crates-io]`, and
  `lime/native/flight/desktop-window/sdl3-src-lock.patch` drops the crate's registry source from Flight's `Cargo.lock` so
  `--locked` accepts it. Both go once SDL takes the change and Flight moves to an `sdl3-src` that has it.

## SDL host: transparent windows (2026-12-21)

**landed** at Flight 4c413c7d, with the matching Winit option. The patch is removed. The overlay asks with
`flight_set_sdl_host_options_transparent` and `flight_create_winit_native_window_with_transparency` (Lime's
`transparent` attribute now reaches Winit windows too), and reads it back with `is_sdl_host_transparent` /
`is_winit_host_transparent`.

- **Patch.** `lime/native/flight/desktop-window/sdl-transparent-window.patch` (`flight-host-sdl`) adds `SdlHostOptions.transparent`.
  The window is made with `SDL_WINDOW_TRANSPARENT`, and `SDL_VIDEO_X11_NET_WM_BYPASS_COMPOSITOR` is `0` while it is
  made and restored after, as a window that needs the compositor must not ask it to step aside, and the hint would
  otherwise hold for later windows. A GL window also needs an alpha channel, which its context attributes already
  carry (`alpha`). No OpenFL or Lime names.
- **Why.** Lime 8.4's `transparent` window attribute. Flight's SDL host had no way to ask for a transparent window,
  and every window asked the compositor to bypass it.
- **Ask.** Take the option as is, and a matching one for the Winit host (`with_transparent`), which lime-flight does
  not yet ask for.

## SDL host: drop events (2026-12-21)

- **Patch.** `lime/native/flight/desktop-window/sdl-drop-events.patch` (`flight-host-sdl`) adds `SdlHost::on_drop`, with a
  `SdlHostDropKind` of `Begin`, `File`, `Text` or `Complete` and the path or text. Each part of a drop is reported in
  the order SDL sends it, and a drop that names no window (as on the application's icon) reaches every window, as the
  event router already does for other windowless events. It is a method, as Flight's FFI inventory requires every
  free public function of the crate to be lowered. No OpenFL or Lime names.
- **Why.** Lime 8.4's `onDropStart`, `onDropText` and `onDropEnd`. Flight's `HostInputDropFileCapability` gives only
  files, so text drops and the grouping of files dropped together were lost.
- **Ask.** A drop capability in `flight-input` with the same four parts, on both hosts. Winit 0.30 reports only files
  (`DroppedFile`, after `HoveredFile`), takes only `text/uri-list` and drops paths that don't resolve on disk, so a
  Winit host could only give `File` parts there until Winit reports text drops.

## Flight 4c413c7d re-pin (2026-12-21)

Flight-hx 9f833144 pins Flight develop 4c413c7d. Upstream verified this pin on Linux X11 only; every desktop
window capability below that we now take from Flight (stacking, move/resize, keyboard grab, pointer confinement,
pixel cursors, theme, scale, transparency) is known good on X11 and untested by us elsewhere.

- **Retired:** `sdl-background-watch.patch`, `sdl-gamepad-vanished.patch`, `sdl-transparent-window.patch` (landed).
- **Declined, removed:** `sdl3-src-wm-name.patch`, `sdl3-src-lock.patch` and the crate-patch machinery.
- **Adapted, removed:** `winit-x11-notices.patch`. Flight's own X11 window state (R1.4) reports hide and minimize
  independently, not in Lime's order, so the overlay keeps the notice source on its own X11 connection (libX11
  loaded at run time, no new dependency) and polls it before each Winit pump. No Flight change.
- **Kept:** `flight-canvas.patch`. (1) The GL/WGPU shape-fill fallback paints with tiny-skia into the overlay
  canvas's pixmap; Flight registers no shape rasterizer and its native canvas does not lend its pixmap. (2) R4's
  `draw_canvas_rich_text_into_pixels` takes no device scale and draws no caret or selection. (3) Our text canvas
  uses rounded desktop advances. Monochrome antialiasing is no longer a reason; Flight has `GlyphAntialiasing`.
- **New, `bindgen-generic-pointer.patch`** (`flight-bindgen`): the section's host facade carries all pointers with
  one generic carrier, and the new desktop window glue takes scalar out-pointers (`uint32_t *`, `double *`,
  `const uint8_t *`), which bindgen then refused ("conflicting C++ pointer carriers", then an extern mismatch).
  The patch leaves functions with scalar pointers out of the typed host facade; the raw externs still carry them,
  and the overlay calls them from Rust. Ask: typed carriers for scalar pointers in the host facade.
- **New, `host/patches/web-pointer-exact-position.patch`** (`host-web`): pointer positions are now local to the
  canvas, but computed as `x / drawnWidth * backingWidth`, so a whole-pixel position on an unscaled canvas came out
  as 110.00000000000001 and a stage coordinate as 15.000000000000007 (`PublicStageWebSmoke` scaled pointer).
  The patch multiplies first. Ask: take it.

## Flight 211bba2d re-pin (2026-12-21)

Flight-hx 4718ecaf pins Flight develop 211bba2d. All four carried source patches apply unchanged:
`flight-canvas.patch`, `sdl-drop-events.patch`, `bindgen-generic-pointer.patch` and
`web-pointer-exact-position.patch`. Like 4c413c7d, upstream verified this pin on Linux X11 only.

- **Nine-slice geometry mapping: adopted.** The desktop overlay maps scale9 geometry with
  `create_shape_scale9_mapper_from_grid` and `map_scale9_shape_commands` under one host-wide bounds state carrying
  `register_shape_draw_triangles`. Our Rust geometry remap and the Haxe remap are deleted. The asks for bounds state
  on the C mapping and for a C listing of the textures in a command list are **resolved** (the round trip that
  needed them is gone).
- **Nine-slice paint mapping: not adopted.** Flight's per-region paint model does not match the OpenFL 9.5.2
  fixtures, and no Flash reference settles which is right (see flight-gaps, "Open: nine-slice paint model"). The
  overlay keeps the 9.5.2 paint rules after Flight's geometry mapping. Three findings for upstream follow; the repro uses `flight-shape` alone with grid (8, 6, 16, 8) on bounds 32×20 at scale 2×1.5.
  Source: `evidence/scale9-211bba2d/scale9_repro.rs` beside the repo.
  1. **The line split drops the stroke thickness.** `split_line_paint` keeps only the last line command and
     re-emits it after each `endStroke`. For `lineStyle(4, …)` then `lineTextureStyle(texture, null)` then
     `drawRectangle`, the mapped stream is `lineStyle, lineTextureStyle, endStroke, lineTextureStyle, drawPath,
     endStroke, …`: no `lineStyle` follows the first `endStroke`, so the texture stroke has no thickness and draws
     nothing. Ask: re-emit the full line state (the `lineStyle` and its paint) before each region's pieces.
  2. **The fill split drops triangle geometry, and the explanation misses it.** `split_fill_paint` flattens a fill
     group's geometry through `append_shape_geometry_command`, which has no `drawTriangles` path.
     `beginTextureFill, drawTriangles, endFill` maps to `moveTo, endFill`, while `explain_scale9_shape_paint`
     reports `complete`. A `drawPath` carrying a fourth argument also lost its geometry in our adapter (not yet
     reproduced against Flight alone). Ask: leave UV-mapped triangles to the vertex rule (their paint follows
     the UVs) or split them, and have the explanation report geometry the split cannot carry.
  3. **Cost.** With paint registered, a 40-command shape (8 rows of a gradient fill, a radial gradient stroke, a
     bitmap fill and triangles) maps in 1038–1180 µs per call (HashLink and hxcpp, SDL and Winit; our desktop
     SDK). The same shape maps in 56–58 µs with Flight's geometry mapping plus our Rust paint rules, which are
     doing the full work while the paint split drops the triangles. In the release-build repro, 56 commands take
     210 µs with paint and 9 µs geometry-only. Ask: profile the split. The flattening at a tenth of a unit under
     the largest region scale, and the per-region `clip_contours` over every contour, look like the cost.
- **Adapted: Canvas skewed linear gradients (64537e7da).** Flight now places a skewed linear gradient's end point on
  the normal of the matrix's y axis. Our Canvas repeat/reflect scale9 tile built its gradient with a y axis of
  (0, 1), so its bands turned. The tile matrix now keeps the paint's y axis. No Flight change.

## Flight bb3653c7 re-pin (2026-12-22)

Flight-hx 5cc4ac98 pins Flight develop bb3653c7, 36 commits after 211bba2d. Flight-hx's own producer patches add
`0024-skip-interaction-guards.patch` beside 0023.

- **Our patches.** `flight-canvas.patch`, `sdl-drop-events.patch`, `bindgen-generic-pointer.patch` and
  `web-pointer-exact-position.patch` all **still apply, unchanged**: none of the files they patch changed in the
  range. `scripts/flight-cache-stencil-web.patch` is **retired** and deleted: nothing applied it, and Flight
  already allocated the depth-stencil attachment for render caches at 211bba2d (the patch applies only in
  reverse there and at bb3653c7).
- **Closed-path strokes (33ddccf23).** Flight now strokes the closing segment of a closed path and outlines it as
  a two-loop ring. No fixture changed: the HashLink and hxcpp harness compares report 123 passed with the same 3
  text failures and 1 blocked as at 211bba2d, the browser compare 107 passed and 20 blocked, and StageScale9 is
  20/20. No adapter change.
- **Nine-slice paint (82f5e6f18, 846482f12, 953f7cb0f).** Radial gradient and texture fills and radial strokes
  are now fixed per region, and radial strokes are refused at non-normal scale modes. The overlay still maps
  only geometry through Flight and keeps the 9.5.2 paint rules, so this does not reach us. The three asks of
  the 211bba2d re-pin were re-run with the same repro. The log is
  `evidence/scale9-bb3653c7/scale9_repro.txt` beside the repo.
  1. **Line state: open.** The mapped stream still has no `lineStyle` after the first `endStroke`.
  2. **Fill-group triangles: open.** `beginTextureFill, drawTriangles, endFill` still maps to `moveTo, endFill`,
     and `explain_scale9_shape_paint` still reports `complete`.
  3. **Cost: still open.** In the release-build repro on an idle machine, 56 commands map in 150–158 µs with
     paint and 4.1 µs geometry-only (210 and 9 at 211bba2d). Both got faster, but paint is now about 37 times
     geometry-only, against 23 times before. Our hybrid (`Scale9MapBench`, 8 rows of 40 commands) maps in
     55–58 µs per call on all four lanes, HashLink and hxcpp under SDL and Winit, the same as at 211bba2d
     (`evidence/scale9-bb3653c7/bench-hybrid.txt` beside the repo).
  Nothing more moves to Flight.
- **Signals (4ae8bc70e, fda11e620).** Once slots are consumed before they run, and `getSignalSlotCount` is added.
  No change for us: no openfl-flight or lime-flight code connects a once slot (every `connectSignal` is a plain
  connection), and OpenFL's and Lime's once-listeners are our own `EventDispatcher` and `lime.app.Event`.
- **Node (3b77365eb).** The `AppearanceFlags` namespace became `add`/`any`/`clear`/`has`/`removeAppearanceFlags`.
  Nothing here used it.
- **App (c0f8c33b5).** Window render observers are free functions and `set_window_icon_pixels` takes a
  `Uint8Array`. Our window icon goes through the desktop-window overlay, which calls the host's
  `set_icon_pixels` capability, still `&[u8]`; unchanged.
- **Effects (6a306c2c8) and animation (8b1fb27fd).** The shared flip-y resolution and `Float64Array` samples need
  no change here.
- **Externs.** The generated externs only gained functions (the five above, `getSignalSlotCount`) and
  `AppUnsubscribe`. Everything compiles unchanged.

## Hosts: drag and drop with actions (2026-12-21)

- **Need.** Lime 8.4's `Window.dropTarget`, `onDragEnter`/`Over`/`Leave`/`onDrop` with a chosen `dropAction`, and
  `doDragDrop`. Neither host lets a window answer a drag with an action, read its data in several types while it
  hovers, or start a drag out.
- **Workaround.** `lime/native/dragdrop` speaks XDND itself on X11 (carried from native-desktop), beside the host,
  through `XdndProxy`.
- **Ask.** A drag capability in `flight-input`: enter, over, leave and drop with the source's actions and offered
  MIME types, a synchronous answer with the action, data read by type while the event runs, and a drag-out call
  that ends with the action taken. SDL 3 gives none of this; Winit reports only files.

## Template for new entries

```markdown
## Component: short description

**Status:** open | workaround | filed | resolved

Description of what openfl-flight needs and why.

**What's needed:** specific Flight API change or addition.

**Current workaround:** what openfl-flight does instead (or "none").

**Source:** path to the architecture record or package doc where this was identified.
```

---

## 2026-11-16 — Flight 0.6.0 render migration (builder2)

### Provenance and actual target results

Compared Flight `6de435ab867777a9945c7400458686ff046df9b9` with full-history
checkout HEAD `e2771783be94ae973295d77cd3c178b5df74ca2d` (well past
`81d74a4f0bd8b92891929059e70cbc106502ee50`). The latter is Flight 0.6.0:
`108af59f1` retires the transpiled implementation; `78ccc15c6` replaces the
legacy backends with Rust-generated externs; `e2771783b` fixes module-name
collisions. HEAD's extern provenance names Flight source
`49c510e875461a9235b24ee846015ec1b47acd2a` plus three producer patches.
This is an intentional API/ABI replacement, not evidence of fixture drift.

Haxe 4.3.7, Neko 2.4.1, hxcpp 4.3.2, Lime 8.3.2; samples revision
`56422354da339e13dea1be35de42113deda7bb05`. Flight registered with
`haxelib dev flight /tmp/flight-hx`; PATH and HAXE_STD_PATH persisted in
`/etc/sandbox-persistent.sh`. No fixture was changed or captured.

| Check at Flight e2771783be94ae973295d77cd3c178b5df74ca2d | Build result | Runtime result |
| --- | --- | --- |
| `haxe test/harness/compare-js.hxml` | FAIL: JS requires `flight_esm` | BLOCKED; this hxml also uses `--no-output` |
| Same, adding `-D flight_esm -lib lime:8.3.2` | FAIL: removed SDK/type imports | BLOCKED |
| `haxe test/harness/compare-cpp.hxml` | FAIL: removed `flight.Sdk`, `flight.types.*`, typed-array imports | BLOCKED |
| `bash test/conformance.sh 'html5 cpp'` — HTML5 | 0 pass / 24 fail / 3 xfail / 5 skip | BLOCKED; samples are built, not launched |
| Same — C++ | 0 pass / 24 fail / 3 xfail / 5 skip | BLOCKED; samples are built, not launched |

HTML5's first failure is the ESM gate; C++ samples first fail because
`native/bin/Linux64/libflight_ffi.so` is absent from the Git checkout. These are
build failures, not 24 individual behavioral regressions. The historical HTML5
24/0/3/5 result is therefore lost at the build stage. Corrected conformance
reporting preserves nonzero exits and diagnostic failures, so these counts
are real failures rather than the previous false PASS reports. Native runtime
packaging/HashLink bring-up belongs to builder3; no local substitute was added.

### Facade replacement map

[Exact consumer inventory](flight-render-call-sites.json) records 150 referenced
function symbols and 378 source locations, including aliased imports, both
`Sdk.*` importers, and generated private rendering helpers. It records old
signatures and distinct new JS/native signatures where the same module/name
survives. Empty new declarations mean the old module/name is absent, not that
no renamed equivalent exists. Field/constant and lifecycle changes are mapped
below. The inventory's adapter commit fixes the meaning of its line numbers.

| Old facade | Flight 0.6.0 replacement / missing capability | Adapter impact and classification |
| --- | --- | --- |
| `Scene2D` | Module functions plus `flight.Scene2D`, `Sprite`, runtime/data abstractions. `createScene2D` → `createScene2d`, `setScene2DSize` → `setScene2dSize`, `getScene2DRoot` has no interchangeable replacement: the new `getScene2dRoot` is a node-to-containing-scene membership query, not a scene display-root getter. `createSprite`/`createDisplayObject` take no partial options. | Adapt casing/module calls in Stage, DisplayObject, Tile, TileContainer and Video; move sprite initialization after allocation. `Video.new` currently passes `{data:{texture:...}}`. Native Scene2D exposes dimensions, not the old root/color object fields; the display-root accessor and color/property configuration need an upstream contract; see the later native ownership/readiness findings. |
| `Render`, `Scene2DCanvas`, `Scene2DGl`, `RenderGl`, `EffectsGl`, Cairo helpers | Facades absent. RenderStateFields, RenderQueue, RenderTargetDescriptor and other data declarations exist but do not replace create/prepare/draw/register/cache/effect-runner functions. | Flight binding gap: Window and BitmapData.draw cannot delegate their existing render lifecycles. No local renderer port. `Sdk` is also absent; explicit supported module imports are adapter work only after capability bindings exist. |
| `Bitmap` | Module functions and native `Bitmap` pointer handle / JS dynamic abstraction. Most CPU operation names survive. `createBitmapFromCanvas` and `getBitmapColorBoundsRectangle` are absent. | BitmapData, Window and DisplacementMapFilter need an explicit pixel buffer/region bridge. Native handles do not expose `data`, `width`, `height`, `version`, `alphaType`; missing accessors are a Flight binding gap. Region x/y/width/height are required Int arguments instead of optional Float defaults. |
| `Bitmap` buffers/color | Native `createBitmap` takes `haxe.Int64` color; JS takes nullable Int. Native extract/write operations require buffer lengths; premultiply/unpremultiply require both source/destination lengths. Color scale/bias takes an opaque `ColorScaleBias` handle instead of a structural object. | Adapter work: typed color conversion, lengths, integer clipping, ownership. Flight gap: usable construction/configuration/access for opaque color and pixel carriers. Preserve OpenFL ARGB ↔ Flight RGBA and premultiplied/straight conversions. |
| `Texture` | `createTexture2D` → zero-argument `createTexture2d`; generic `createTexture` survives; queries/mutations acquire `Texture` suffixes (`getTextureSourceTexture`, `setTextureUvFromPixelRectTexture`). Sampler factories survive; `createSampler` no longer accepts options. | Bitmap, Graphics, Tile, Tileset, Video and four Context3D texture adapters need API/ownership updates. Native CreateTextureOptions is opaque without construction fields; video-texture create/set/destroy and cube-face setters have no same-name binding. Capability/typed-source access is upstream work; names/imports/lifetimes are adapter work. |
| `Effects` | Effect factory names survive as module functions but take zero arguments and return Dynamic. Native typed effect declarations such as BlurEffect have no configuration fields. Defaults/padding names change (`getRenderEffectDefaults` → `getEffectDefaults`, `normalizeRenderEffect` → `normalizeEffect`, `validateRenderEffectList` → `validateEffectList`). | Shader and five concrete filter adapters currently pass options. Removing those arguments would silently discard blur radii, color, angle, strength, convolution kernel and custom uniforms. Require configurable effect bindings; do not default the filters merely to compile. |
| `TextLayout` | Entire facade absent; TextLayoutParams/Result remain as data types. `Text` has RichText text width/height, line metrics/count, char-index and scroll queries, but no same-name computeTextLayout, measurement-provider, format-range construction, or full character/paragraph geometry facade. | TextField needs an API rewrite, partly via Text, gated on missing layout/measure/query bindings. Compare 18 used TextLayout function names in the inventory. Metric units, fallback measurements, line indexes and scroll conventions require fixture validation. |
| `TextInput` | Facade absent. TextInputState/HistoryEntry data declarations do not expose manager, editing, focus or selection operations. | Flight gap for TextField and StageText. Require selection anchor/caret, focus/blur, enable/options, restrictions/password, caret scroll, state retrieval and host input connection. Preserve cancellable TEXT_INPUT before CHANGE. |
| `Node` | Module functions retain hierarchy and invalidation operations. Native node arguments/results frequently become Dynamic. `convertNodeVector2LocalToGlobal`, `convertNodeVector2GlobalToLocal`, `setNodeColorAdjustments` are absent; `setNodeColorAdjustmentsTint` only supports tint. | Ten direct adapter consumers need handle/accessor changes. Dynamic does not establish a usable native node object: DisplayObject.__syncFlightNode writes x/y/alpha/visible and matrices, and Bitmap/Tile write sprite.data.texture. Require full transform and adjustment bindings; tint alone cannot implement ColorTransform or ColorMatrixFilter. |
| `Signals` | Module exposes connection/scope controls and timers; `createSignal`, `connectSignal`, `emitSignal`, `cancelSignal` and generic Signal type are absent. Native timer callbacks use fn/context carriers, JS callbacks remain logical functions. | Thirteen direct consumers, including Stage/Window, text and host services. Require a callback connection/emission/cancellation seam; connection controls alone cannot register a listener. Preserve mutation safety, cancellation and reentrant callback ordering. |
| `Font` | Module factory `createFontResource()` no longer takes a family; native FontResource is opaque, with no family field. `flight.hostLime.LimeFonts` removed. | Font's earlier init-before-super guard remains valid adapter logic, but cannot initialize or register a native font family without a new Flight capability. File a binding/host-font gap, do not remove font metadata. |
| `Scene3D` | Facade absent. Data types with Scene3D names are not a scene create/prepare/render API. | No direct Scene3D facade calls in this adapter; existing Context3D already has raw-draw gaps. Texture classes are impacted separately. This does not prove 3D parity or justify a new adapter renderer. |

### Meaning changes and rendering invariants

Native pointers require matching free/release functions. JS synthetic free helpers
are no-ops, while SDK release operations still have semantics. Class aliases and
`cast` cannot convert old structural partial objects or GC-managed buffers into
native-owned entities. The new `Bitmap.free` capability also supersedes the old
claim that Flight has no explicit bitmap disposal; ownership of shared BitmapData
and texture references still needs a deliberate adapter policy.

The highest-risk paths from recent adapter work are:

- **DPI:** Window's constructor records browser DPR before Stage uses window scale;
  GL state also sets renderTransform2D from computeWindowDeviceTransform. Preserve
  logical stage coordinates and exactly one device scaling step. Recheck DPR 1/2,
  allowHighDPI false, and window resize after the new host/render API is exposed.
- **Cache/effects:** Window binds caches, advances stage render transforms, refreshes
  caches children-first, prepares the scene, applies effects, draws, then restores
  original cache targets. Preserve grow-only allocation minima, filter padding,
  per-pass transparent clears, and source/destination non-aliasing. Private helpers
  getGlRenderCacheTarget, ensureTargets__glCache, resizeGlRenderTarget,
  clearGlRenderTarget and getGlRenderEffectRunner are all retired at HEAD.
- **CSS:** DisplayObject clones filters, updates CSS strings, and invalidates appearance;
  Window synchronizes active strings after prepare and explicitly clears previously
  bound filters. An absent Canvas/Cairo facade cannot be replaced by property-only
  synchronization without losing rendering behavior.
- **Bitmap smoothing:** Bitmap rebuilds the texture with linear/pixel-art samplers and
  invalidates appearance when smoothing changes. Recheck texture source versions,
  shared bitmap users and premultiplied alpha; merely preserving the public flag
  does not establish sampler parity.
- **Fonts/text:** Font.__fromLimeFont can run before the subclass calls super; preserve
  lazy initialization and family metadata. TextField's layout result is fresh per
  query and its render/selection nodes are retained. Check shared-versus-fresh
  query results, cancellation before text-change notifications, and UTF-16 indices.

None of these invariants was visually or behaviorally retested on 0.6.0 because
all relevant builds fail first. Preserve the pinned checks and fixtures during
planning; proposed upstream APIs must be exercised before deleting adapter state.

### Per-file port estimate

Planning estimate: **33 core render/text/texture files need substantive adaptation,
plus 8 cross-package signal consumers: approximately 41 files**. This is a file
count, not an effort or completion guarantee. The inventory counts 36 direct
facade consumers; five additional field/type-only consumers are listed explicitly.
Pure inherited display subclasses are not automatically counted as rewrites.
Large means a lifecycle/representation rewrite; medium means handle/configuration
or callback bridging. Small still requires semantic validation, not only imports.

| File under src/openfl | Size | Required adaptation |
| --- | --- | --- |
| display/Window.hx | Large | Host/render state, DPR, registries, CSS, cache/effect targets, bitmap resolver |
| display/BitmapData.hx | Large | Pixel storage, native carriers/ownership, CPU operations, draw/encode lifecycle |
| display/DisplayObject.hx | Large | Node fields/transforms, color adjustments, render/cache state |
| display/Stage.hx | Large | Scene root/properties, host event wiring and frame lifecycle |
| display/Graphics.hx | Large | Geometry/material/texture-backed shape payloads and ownership |
| text/TextField.hx | Large | RichText handles, layout, selection/input and event cancellation |
| text/StageText.hx | Large | Native text manager/focus/selection and retained scene nodes |
| display/Bitmap.hx | Medium | Native sprite payload and texture/sampler ownership |
| display/DisplayObjectContainer.hx | Medium | Node hierarchy handles and child ordering |
| display/NativeWindow.hx | Medium | Window handle and signal callback bridge |
| display/SimpleButton.hx | Medium | State nodes and pointer/cancel signal bridge |
| display/Tile.hx | Medium | Sprite data, texture/UV fields, transform invalidation |
| display/TileContainer.hx | Medium | Native node child list and transform ownership |
| display/Tilemap.hx | Medium | Native scene children, size and appearance synchronization |
| display/Tileset.hx | Medium | Atlas/texture sources and UV carrier ownership |
| display/Shader.hx | Medium | Custom-effect configuration and uniforms |
| display3D/textures/CubeTexture.hx | Medium | Native cube storage/upload/face configuration |
| display3D/textures/RectangleTexture.hx | Medium | Native texture construction/source upload |
| display3D/textures/Texture.hx | Medium | Native texture construction/source upload |
| display3D/textures/VideoTexture.hx | Medium | Video resource/texture update and release lifecycle |
| filters/DisplacementMapFilter.hx | Medium | Retained bitmap region and pixel carrier conversion |
| filters/BevelFilter.hx | Medium | Typed effect options, colors, angles and source mode |
| filters/BlurFilter.hx | Medium | Native blur descriptor/radius configuration |
| filters/ConvolutionFilter.hx | Medium | Kernel/alpha options and array carrier |
| filters/DropShadowFilter.hx | Medium | Inner/outer effect configuration and source mode |
| filters/GlowFilter.hx | Medium | Inner/outer effect configuration and source mode |
| text/Font.hx | Medium | Font family/resource ownership and host registration |
| media/Video.hx | Medium | Sprite allocation, video texture source/lifetime |
| filters/BitmapFilter.hx | Medium | Additional type-only consumer: effect storage and config lifecycle |
| filters/ColorMatrixFilter.hx | Medium | Additional consumer: opaque adjustment/matrix construction |
| geom/ColorTransform.hx | Medium | Additional consumer: structural scale/bias to native carrier |
| display3D/textures/TextureBase.hx | Medium | Additional type-only consumer: TextureLike replacement and release |
| text/StaticText.hx | Medium | Additional consumer: native TextLabel fields and lifetime |
| desktop/NativeApplication.hx | Medium | Cross-package lifecycle signal callback bridge |
| media/SoundChannel.hx | Medium | Cross-package completion signal callback bridge |
| net/Socket.hx | Medium | Cross-package socket signal callback bridge |
| net/URLLoader.hx | Medium | Cross-package progress/status/completion signal bridge |
| net/URLStream.hx | Medium | Cross-package progress/status/completion signal bridge |
| sensors/Accelerometer.hx | Small | Cross-package sensor signal connection |
| ui/GameInput.hx | Small | Cross-package device signal connection |
| ui/Multitouch.hx | Small | Cross-package touch signal connection |

### Joint proposed HashLink port order (builder + builder2)

The user chose pin first, then migrate, with HashLink as the primary harness host;
C++ and JS/flight_esm are secondary. No adapter port commits are authorized until
review accepts the maps/order. This sequence is agreed with builder:

1. **Native foundation:** builder3 proves a real Flight call on HL with matching
   externs/runtime, including allocation, mutation and release. Define the adapter's
   handle ownership and borrowed-versus-owned results. Keep the pinned stack green.
2. **Values:** geometry/scalars, errors, portable bytes and collections first.
   Isolated geometry checks can run here; validate native numeric/color and array
   carriers. Avoid allocating native handles for public OpenFL value objects unless
   required by Flight calls.
3. **Shared scene/event foundation:** signal connection/emission/cancellation,
   Node and Scene2D fields/accessors and minimal application capability bootstrap.
   These support display and event tests across the most packages. The ordinary
   EventDispatcher already owns its OpenFL listener iteration; Flight host signals
   still need a real callback bridge. Scenarios.all eagerly imports the full suite,
   so a partial port does not by itself compile or pass all 102 scenarios.
4. **Bitmap, texture and text:** CPU bitmap/pixel access and ownership before
   texture-backed Bitmap/Tile and BitmapData.draw; font family registration and
   TextLayout/Input before TextField/StageText. Run unchanged deterministic fixture
   groups, then rerun dependent display/geometry/event scenarios.
5. **Full host services:** Application/Input, FileSystem/Net/Loader and audio
   decode/playback after their capability bindings exist. Preserve async callback
   and event ordering; do not substitute local HTTP/filesystem/signal backends.
6. **Rendered behavior:** Window Canvas/Cairo/GL, cache capture, CSS filters and
   explicit effect composition last. Revalidate DPR/cache/filter invariants above
   and sample builds, then native/browser rendering independently of state fixtures.

Every step is gated by the dated upstream asks in flight-gaps.md. A missing Flight
binding is not permission to recreate its implementation inside openfl-flight.

## Flight edba4918 patch removals and reductions (builder slice)

The Flight upstream review (`agents/flight-upstream-review-edba.md`) named the API for each patch;
the outcomes and checks are in its Status column.

Removed, because Flight now provides the behavior: the web and native cache-clip patches
(`resolve_render_proxy_clip_transform`), `gl-cache-color` (the GL colour fold, registered by
the tiles overlay), `flight-atlas-quad-raster-web` (`computeRasterRectangle` and
`computeRasterOrigin`), `packed-region-rows`, `wgpu-mipmap-layers`, `wgpu-compressed-copy-extent`,
and the canvas spacing, WebGPU spacing and sampling web text patches.

The five patches reduced here were all removed at afc19e5d; see the next section.

## Flight afc19e5d builder patch removals

Flight afc19e5d covers, or OpenFL now implements without a patch:

- Convolution, all five patches: `24ae9ad22` (WGPU preserveAlpha as GL), `287dd8481` (GL 15x15), `5da16330b` and `01b1f4f87` (WGPU large-kernel runner, registered by the filters overlay).
- Deflate member inspection, Rust and web: `9a21823c2` (`decode_deflate_member` / `decodeDeflateMember` keep the prefix and bytes consumed on failure).
- Echo slots and source sends: `5fc26b86c`, `2108125fa`, `25adeac8e`, `c533535fc`. The overlay builds buses and sends on Flight's mixer and registers its EFX echo and send filter as OpenFL effect kinds through the service mixer registry.
- Shape raster layout: `40df0e52b`, `20ec5692f` (`RasterScaleMode::Screen`).
- Backdrop copy usage: `7110907c9`; the filters overlay turns on Winit presented-frame capture when a backdrop blend first appears.
- Wrapped trailing space, Rust and web: `1e6830878`, `9a4f168b5` (per-node `wrappedTrailingWhitespace`; TextField keeps the space when a run is justified).
- Group text spacing (web): `3c73a2ca2`.
- Short shaping cache: the edba4918 per-layout memo.
- Unchanged bitmap upload reuse and the WGPU frame prefix: Flight declined both. The tiles overlay carries the upload reuse, and Stage3D submits its batch on its own before the frame.

## Flight 27d25647 text and audio patch removals

- `50634bde5` supplies single-count text tracking and retires
  `letter-spacing.patch`. The OpenFL terminal-space correction moved to
  `flight-wrap.patch`.
- `90789b69f` supplies native renderer tracking and retires
  `render-letter-spacing.patch`.
- `805b7b049` and `3bdb53067` supply font metrics to layout and retire
  `font-vertical-metrics.patch`.
- `4ec002356` supplies pausable device clocks and retires
  `flight-device-suspend.patch` as a separate entry. The sample-stream
  patch uses Flight's mixer suspension state while SDL continues emitting silence.
- The bounded PCM queue still needs the native mixer capabilities for direct
  filters, auxiliary echo and filtered sends. Their three separate FFI
  exclusions moved to `flight-sample-streams.patch` alongside their Rust owners.

See the [text, audio and compression disposition](flight-repin-27d2-text-audio.md)
for the remaining patches and their probe coverage.


### Cursor images and minimizing on focus loss (2026-12-19)

- `openfl_desktop_window_custom_cursor`: a cursor from RGBA pixels and a hot spot, through
  `SDL_CreateSurfaceFrom` and `SDL_CreateColorCursor`, owned by the window and shown again by cursor style 12.
  Flight's cursor capability takes system cursors only. Winit has `CustomCursor`, but it is made through the active
  event loop, which Flight's Winit host does not expose, so Winit windows report it unsupported for now.
  **Landed** at Flight 4c413c7d as `DesktopWindow::set_pixel_cursor` on both hosts; the overlay keeps only the last
  image for cursor style 12, and Winit windows now show it.
- `openfl_desktop_window_minimize_on_focus_loss`: a per-window setting applied to SDL's
  `SDL_VIDEO_MINIMIZE_ON_FOCUS_LOSS` hint by the window that has focus, as Lime's SDL window does. Flight has no
  such setting; Winit has no equivalent, and the setting is kept but has no effect there.
- SDL's `SDL_SYSTEM_CURSOR_NOT_ALLOWED` (10) and Winit's `not-allowed` cursor, which Flight's cursor set lacks.

### Windows with no draw or present context, and their platform handles (2026-12-23)

- **Ask: a window backend that makes no draw or present context.** A Flight window today always comes with one:
  - on SDL, Flight's GL host makes an OpenGL context;
  - on Winit, the host makes a WGPU device and surface.

  An application that draws through its own graphics API, as Lime 8.4's Vulkan windows do, needs a window that
  Flight shows, sizes and delivers input for, but never draws or presents to. With a context already on the window,
  a driver that allows one presentation engine per window can refuse the application's own surface
  (`VK_ERROR_NATIVE_WINDOW_IN_USE_KHR`); Wayland with EGL, or a WGPU swapchain that is itself Vulkan, are the likely
  cases. The proposal:
  - a render-backend choice of "none" for `SdlHostOptions` and for Winit's host, which leaves the context out and
    keeps every other window capability;

  Patched here for both hosts (review-6fe89b5e), with no Lime names in Flight:
  `lime/native/flight/desktop-window/window-without-renderer.patch` adds `SdlHostRenderBackend::None`, owned by the FFI as a WGPU
  window is, and `WinitHostOptions::presentation_surface`. On SDL it doesn't add `SDL_WINDOW_VULKAN`: the window takes
  its surface from its platform handles, so the flag isn't needed here. lime-flight's use is recorded in
  `agents/flight-gaps.md` (Lime 8.4 Vulkan).
- **Ask: a window's platform handles.** `openfl_desktop_window_native_handles` (`lime/native/flight/desktop-window`) gives an
  SDL or Winit window's display and window handles, as raw-window-handle reports them (Xlib, XCB or Wayland), for a
  Vulkan surface. `flight_get_native_window_descriptor` takes Flight's own native window handle, not an SDL GL host
  or Winit host, so the overlay reads them from `flight_host_sdl`'s and `flight_host_winit`'s handle accessors. A
  Flight call on the desktop window would replace it.

### Waiting for events between frames, and waking the wait (2026-12-23)

- **Ask: a pump that waits for the next event, and a wake from any thread.** A consumer that drives its own frames
  (Lime 8.4's desktop loop, which lime-flight follows) sleeps until its next frame or timer is due, but must wake at
  once for input, and when another thread asks for a frame or hands something to the main thread. Flight's pumps
  never block, so the loop could only sleep in short slices and poll: at an idle frame rate of 1 it woke 350 to 1300
  times a second, where Lime's loop wakes under 75 (`app.FrameLoopTest`). The proposal, for both desktop hosts:
  - a pump that waits up to a timeout for the first event when none is queued, and queues what comes for the
    windows it names, as the non-blocking pump does;
  - a wake handle that ends that wait from any thread.

  SDL 3 already gives both (`SDL_WaitEventTimeout` with no event, and `SDL_PushEvent` of a registered user event
  from any thread), so `lime/native/flight/desktop-window` calls them directly (`openfl_desktop_wait_events`,
  `openfl_desktop_wake_events`). Winit is patched here, with no Lime or OpenFL names in Flight
  (review-fbb79da7): `lime/native/flight/desktop-window/winit-event-wait.patch` adds `wait_for_winit_host_events`, which pumps the
  shared loop with a timeout under `ControlFlow::Wait` and restores `ControlFlow::Poll`, and `create_winit_host_wake`,
  a `WinitHostWake` over the loop's `EventLoopProxy`. The overlay's `openfl_desktop_wait_winit_host` calls them.
  lime-flight's use is recorded in `agents/flight-gaps.md` (Lime 8.4 frame loop waits).

### Windows' GL contexts sharing objects (2026-12-24)

- **Ask: an SDL window's GL context shares objects with the context current when it is made.** Flight's SDL host
  made each window's GL context on its own, so one window's textures and buffers could not be drawn in another.
  Lime's SDL backend shares each new window's context with the current one (`SDL_GL_SHARE_WITH_CURRENT_CONTEXT`),
  falling back to an unshared context where sharing is refused, and Lime 8.4's `OpenGLTest`
  (`testWindowsShareTextures`) checks that a texture made for one window is one in another's context.
  `lime/native/flight/desktop-window/sdl-gl-context-sharing.patch` sets the attribute when a GL context is current as the window
  is made, retries without it if creation fails, and clears it after. It has no Lime or OpenFL names. lime-flight's
  use is recorded in `agents/flight-gaps.md` (Lime 8.4 OpenGL calls).

### SDL service hosts reachable from one thread, where OpenAL is called from any (2026-12-28)

- **Feedback: an SDL service host is found only on the thread that made it.** `flight-ffi`'s
  `sdl_services_glue.rs` keeps the hosts in a `thread_local!` registry (`FFI_SDL_SERVICE_HOSTS`, of `Rc` entries),
  so a call that looks a host up by handle from another thread finds nothing. OpenAL may be called from any thread,
  and Lime's video source feeds its sound from a thread of its own; our sample-queue calls there failed as if the
  device had failed, the voice stopped, and Lime 8.4's `VideoSourceTest` (`testRateKeepsTheSoundPlaying`) saw its
  queued sound counted as played at once. The audio capabilities themselves are already thread-safe (their functions
  are `Arc<dyn Fn + Send + Sync>` over the mixer's own locks, as SDL's audio thread uses them), so it is only the
  lookup.
- **What lime does instead:** the `desktop-audio-samples` overlay keeps each host's `HostAudioCapabilities` when it
  is first used on the host's thread, and a stream call on another thread uses them; the device status, which needs
  the host, is read only on its thread, and what was kept goes with the device, as a later host can reuse the
  address. Recorded in `agents/flight-gaps.md` (Lime 8.4 sound from other threads).
- **Ask:** a thread-safe handle to a host's audio capabilities (for example an `Arc` the host hands out, or a
  `Send + Sync` registry for the audio facet), so a binding does not keep its own copy, and a stated rule for which
  host calls may come from other threads.

## Flight d3f6ae64 re-pin (2026-12-24)

Flight-hx 211d540c pins Flight develop d3f6ae64, 41 commits after bb3653c7, and carries no producer patches of its
own. The user updated Flight for the patches this repo carried (review-b40edaae). Each was checked against the commit
that covers it:

| Patch | Outcome | Covered by |
| --- | --- | --- |
| `host/patches/web-pointer-exact-position.patch` | Dropped | 9c83d7063 multiplies before dividing in the drawn-canvas step, as the patch did, and in the layout step too. |
| `lime/native/flight/desktop-window/bindgen-generic-pointer.patch` | Dropped | bf0fb799d gives each host scalar pointer its own typed carrier, so the functions the patch left to the raw generator are generated directly (with eb22bf8e7, 36af90aae and 54adcc666). |
| `lime/native/flight/desktop-window/sdl-drop-events.patch` | Dropped; overlay moved | 5d169e522 and 28f7da0dd: `DesktopWindow::set_drop_listener` gives every drop part (begin, file, text, complete) in SDL's order, and windowless drops to every window. The overlay sets the window's listener through a mutable borrow of the host. |
| `lime/native/flight/desktop-window/window-without-renderer.patch` | Dropped; overlay moved | 9f45f2180 and 870692efb: `SdlHostRenderBackend::None` and `WinitHostRenderBackend::None`, with `flight_create_winit_native_window_from_options`. On Winit the window now has no WGPU device either (the patch kept one), which a Vulkan window does not need. |
| `lime/native/flight/desktop-window/winit-event-wait.patch` | Dropped; overlay moved | 78bd3f086, 2d82fc3ec and e70646b98: `pump_winit_host_timeout` and `WinitHost::wake_handle`. Flight's timed pump waits and then pumps, where the patch's wait only queued events for the next pump; an exit seen in the wait is reported again by the next pump. |
| `lime/native/flight/desktop-text-canvas/flight-canvas.patch` | Kept, rebased | 84b628fed links the canvas and text hosts for Winit, but `flight-ffi` still has no direct `tiny-skia` dependency and `draw_rich_text_to_canvas` and `layout_rich_text` are still private. The patch now adds `dep:tiny-skia` to the new `host-winit` feature line. |
| `lime/native/flight/desktop-window/sdl-gl-context-sharing.patch` | Kept | Not upstream (asked above, "Windows' GL contexts sharing objects"). |

The SDL frame-loop wait stays on SDL's own calls (`SDL_WaitEventTimeout`, and `SDL_PushEvent` of a registered event to
wake it). It is not a Flight patch: it waits once for every SDL window without dispatching, which a per-host
`pump_sdl_host_timeout` would not do, so moving it gains nothing here.

- **Nine-slice paint (af719938e).** Findings 1 and 2 of "Nine-slice paint mapping: not adopted" are fixed: the full line
  state is re-emitted before each region's pieces, and `drawTriangles` keeps its geometry
  (`evidence/scale9-d3f6ae6/scale9_repro.txt` beside the repo). Finding 3 (cost) stands: on an idle machine 56 commands map in
  144.6 µs with paint and 4.0 µs geometry-only, still about 36 times. The overlay still keeps the 9.5.2 paint rules,
  since the paint model question in flight-gaps is unchanged.
- **Finding: the hxcpp facade's scalar pointer types lag the C functions (flight-hx 211d540c).** With bf0fb799d and
  1f74ad2cb, `flight_copy_to_audio_buffer_channel` takes `const float *` and the raw extern
  (`flight.nativeapi.NativeCopy`) declares `cpp.RawConstPointer<cpp.Float32>`, but `flight._cpp._fn.Audio` still
  declares `source:cpp.Star<cpp.Void>`. hxcpp emits the call with a `void *` argument, which C++ does not convert to
  `const float *`, so any hxcpp call through the facade fails to compile. 134 facade functions have such a parameter,
  among them the bitmap pixel writes, effect uniforms and compression. Ask: give the facade the typed carrier the
  raw extern has. Until then `lime/tools/flight/flight-typed-calls.mjs` (run by `build-flight-desktop.mjs`) routes those 134
  through a forwarder that casts each argument to the C parameter type, as do the five of this repo's own externs
  that bind such a function (`FlightC` and the custom shader effect binding). On HashLink the facade's `hl.Bytes` still
  fits. **Resolved by flight-hx 0.8.0** (patches 0026 and 0027 type the facades): `flight-typed-calls.mjs` and
  `FlightC` are removed, and the custom shader effect binding calls `flight.nativeapi`. `EmbeddedFonts` follows the HashLink and hxcpp rename of `TextHostPointer` to
  `TextHostUint8Pointer`.
- **Build: the Winit host links the canvas host (84b628fed).** The desktop header now has a `FLIGHT_HOST_CANVAS`
  section, so `lime/tools/flight/build-flight-desktop.mjs` adds it to the profile's expected sections beside its own.
- **Finding: SDL windows on other video drivers panic when asked for their handle (sdl3 0.22.1, 2026-12-24).**
  `get_sdl_host_window_handle` passes through to the `sdl3` crate's `HasWindowHandle`, which on Linux matches the
  current video driver and calls `panic!` for anything but `x11` and `wayland` ("video driver is not supported");
  its `HasDisplayHandle` does the same. Under `SDL_VIDEO_DRIVER=offscreen` (and SDL's dummy and KMSDRM drivers) a
  caller that asks for the handle to learn what kind of window it has therefore aborts instead of being told there is
  none. Ask: have the SDL host return `HandleError::NotSupported` (or `Unavailable`) for those drivers rather than
  reaching the panic, for example by checking `SDL_GetCurrentVideoDriver` first. Until then the overlay asks SDL for
  its driver and requests the handle only on `x11` (`agents/flight-gaps.md`, SDL window notices on X11).
- **Rich text into caller pixels (`flight_draw_canvas_rich_text_into_pixels`) versus `flight-canvas.patch` (2026-12-24).**
  The patch has two halves. `dep:tiny-skia` is for our own overlay code compiled into flight-ffi: the text canvas
  and the shape-fill fallback, which paints into that canvas's pixmap. It stays whatever happens to text. The
  other half makes the GL renderer's `layout_rich_text` and `draw_rich_text_to_canvas` public, so that
  `BitmapData.draw` of a TextField paints with the stage's own painter. Flight's call could replace that half
  only.
  - **Measured.** For the comparison, our rasterizer also ran Flight's call (`draw_canvas_rich_text_into_pixels`) and
    counted differing pixels. Flight's call used our text canvas, lent through our existing `HostCanvasCapability`,
    so both draws used the same glyphs. The fields came from `PublicDesktopTextProbe` and a scratch probe, all at
    1x, on SDL and Winit; both backends gave the same counts. Logs and the probe are in
    `evidence/rich-text-into-pixels` beside the repo.
  - **Identical (0 pixels differ):** plain text, wrapped and underlined text, a field scrolled to line 2, and a
    bullet format. So layout and the formatted runs are already the same.
  - **Border (434 pixels differ with border and background, 126 with auto-size and a border).** Flight strokes
    `(0, 0, w, h)` over the auto-size bounds. OpenFL 9.5.2 strokes `(0.5, 0.5, w - 1, h - 1)` in both its canvas
    (`CanvasTextField`) and Cairo (`CairoTextField`) renderers, a crisp line on the field's edge pixels, and so do
    we. The harness fixtures record state, not pixels, so OpenFL's renderers are the reference here.
  - **Caret (22 pixels) and selection (1232 pixels).** The call returns only `bool`, so the caller never gets the
    layout and cannot draw the text-input overlay (`draw_gl_text_input_overlay`) as the stage does. The call
    also paints its own selection, a #0078d7 fill at 0.35 alpha drawn only when the field is selectable, which is
    not the stage's.
  - **Monochrome (792 pixels).** The call sends the field's `CanvasTextRaster` through the capability's
    `set_text_raster`, which our text canvas leaves `None`, so the text came out antialiased. Our canvas could
    honour `antialiasing`, but not `hinting` or `fractional_positioning`. It is left unset: once the hook is set,
    `explain_canvas_text_raster` reports every raster field as applied, so the canvas would claim settings it
    ignores (review ruling, 2026-12-24). The GL and WGPU stage renderers call the same hook on this capability,
    and our adapter keeps RichText at the default `Greyscale`, so setting it would not change stage pixels.
  - **Device scale (read from the code, not measured).** The call creates its own surface and paints in its
    identity space at 1x. Our stage text rasterizes at the renderer's pixel ratio (`set_transform(ratio)`), and
    the call has no parameter for it. `BitmapData.draw` always runs at ratio 1 here, so this could not be
    measured.
  - **Not adopted.** The call does not cover the border, caret, selection or scale, so the patch stays.
  - **Ask (smallest, neutral):** make the shared step public, laying out and painting a RichText into a caller's
    `Canvas2DContext` in that context's current transform and returning the `TextLayoutResult`. In Flight's code
    that is `layout_and_paint_canvas_rich_text(context, field, alpha)`. The transform carries the scale, and the
    returned layout lets the caller draw the caret and selection.
  - **Second ask, a correctness fix:** stroke the border at `(0.5, 0.5, w - 1, h - 1)` as OpenFL's renderers do,
    and leave the selection to the caller, or paint it as the GL text-input overlay does.
  - **Third ask:** let a canvas capability declare which `CanvasTextRaster` fields it applies (for example a
    set of applied fields beside `set_text_raster`), so `explain_canvas_text_raster` lists the rest as
    unsupported instead of reporting all of them applied. A host could then honour `antialiasing` alone.
  - **With both:** the overlay would call Flight's painter on its own text canvas, and the GL `pub` half of the
    patch would go. `dep:tiny-skia` would remain until the shape-fill fallback has a Flight rasterizer.
