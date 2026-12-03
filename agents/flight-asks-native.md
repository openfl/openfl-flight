# Native Flight binding requests for OpenFL

Checked against flight-hx `b3a8d979db12cfc592d23488f2b74899c5e3ede9` and its
locked Flight producer `6a8cec10890408e9b494b6c53bd2471a6b0433a0`. The
[call-site map](flight-api-map.tsv) and [gap records](flight-gaps.md) provide
the OpenFL consumers. Requests below target the generated HashLink and hxcpp
bindings. The desktop profile supplies an SDL GL window and render passes,
shared SDL services, and Winit window, WGPU surface, and input carriers.

## Remaining bindings

1. **Display-graph hit testing** — `Stage`, `DisplayObject`,
   `DisplayObjectContainer`, `Graphics`, `InteractiveObject` and
   `SimpleButton` need stage-coordinate point and shape queries over the
   display graph in front-to-back order. Expose the usable shape/region and
   topmost-interactive-target path with a constructible hit-test context, and
   support hit areas, clipping/masks, and node/child hit eligibility. The
   existing overlap, area-query and spatial-target declarations cover parts
   of this path. Document the lifetime of returned node handles.
2. **Signal callbacks** — `Stage`, `Window`, `NativeWindow`,
   `NativeApplication`, `SimpleButton`, `TextField`, `SoundChannel`,
   `Socket`, `URLLoader`, `URLStream`, `Accelerometer`, `GameInput` and
   `Multitouch` need to subscribe to typed signals from Haxe, create and emit
   signals used for adapter routing, and disconnect safely during dispatch or
   disposal. Bind connect, emit and a cancellation path for close, quit and
   interaction events. Existing signal scopes, disconnect and pause/resume
   cover connection management once a subscription exists.
3. **Input subscriptions** — `Stage`, `SimpleButton`, `TextField`,
   `StageText`, `GameInput`, `Multitouch` and `Accelerometer` need event
   delivery from the host input carriers to Haxe. Bind subscriptions and
   teardown for key down/up, pointer down/up/move/cancel and wheel, text
   composition/commit, touch contacts, gamepad hotplug/axes/buttons, and
   accelerometer samples. Include the event fields consumed by OpenFL such
   as modifiers, coordinates, contact IDs, pressure and device IDs. Attach
   methods and polled input state are already exposed.
4. **WGPU frames and render passes** — `Window`, `Stage`, `BitmapData`,
   `Stage3D`, `Context3D`, and the `Context3D` texture classes need to
   acquire a frame from the provided surface, set viewport and attachment
   state, clear and render Scene2D or issue indexed draws, end/submit, then
   present. Include resize/surface loss, offscreen targets and bitmap
   readback, and resource creation/upload for authored shader programs,
   vertex/index buffers, textures and mip levels. The desktop profile lends
   the WGPU device and render target. Bind `createWgpuRenderState`,
   `beginWgpuRenderPass`, `endWgpuRenderPass` and `submitWgpuFrame` or
   equivalent operations that take those handles through presentation.
5. **Async filesystem and HTTP** — `File`, `FileStream`, `FileReference`,
   `FileReferenceList`, `URLLoader`, `URLStream`, `Loader` and `Sound`
   need Haxe-callable service operations with typed completion, errors,
   progress and cancellation. Bind stat, list, read/range, write, copy,
   rename and remove on the filesystem carrier. Bind HTTP request execution
   with method, headers and bytes, and return response status, headers and
   body or chunks. Define completion when aborted, and retain callback
   context through completion or cancellation. Return a distinct missing
   result for stat, including when a path disappears during the call.

## Desktop host capability parity

- **SDL mouse and keyboard** — Export the SDL window's input source and
  input ingress capability to HL and hxcpp. The pinned producer's Rust
  host supplies `get_sdl_host_input_source` and
  `get_sdl_host_input_ingress_capability`. Neither is exported in the
  desktop C ABI or Haxe facade for `FlightSdlGlHost`. The existing SDL
  pump opens, presents, and drains the window, but Haxe cannot attach the
  window to Flight input to observe physical mouse and keyboard events.
  Reuse the generic `Input` attachment functions and specify how long the
  borrowed SDL input handles remain valid.
- **Winit GL and Stage3D** — Supply a Flight-managed GL context and raw
  commands on Winit, or a Flight Stage3D-compatible command surface for
  its WGPU device. Winit currently lends a WGPU device and target. For
  SDL, see [SDL GL commands for Stage3D](#sdl-gl-commands-for-stage3d).
- **WGPU on both hosts** — Expose the SDL WGPU host option, device, and
  window surface through the desktop C ABI and generated HL/hxcpp
  package. The Rust SDL host already shows the WGPU path in `pump_wgpu.rs`.
  Use the same device, target, frame, resize, and surface-loss interfaces
  for SDL and Winit so OpenFL can submit a single WGPU display path on
  both. The pinned SDL C ABI opens a GL window only.

## SDL GL commands for Stage3D

Expose the SDL host's current GL context to HashLink and hxcpp through typed,
host-bound command bindings. `HostSdl.makeSdlHostGlContextCurrent`, the screen
and texture render passes, readback, and presentation already exist. The
pinned native ABI and generated Haxe bindings lack the raw operations that
[`Stage3DGL`](../src/openfl/display3D/_internal/Stage3DGL.hx) must supply to the
shared OpenFL `Context3D` implementation. The Rust renderer already uses the
host's GL context for its internal shader and draw commands.

- **`Program3D`** needs authored GLSL compilation, linking, compile and link
  logs, attribute binding, active uniform and attribute reflection, and scalar,
  vector and matrix uniform uploads. `Program3D` translates AGAL to GLSL before
  upload and also accepts GLSL directly.
- **`VertexBuffer3D`, `IndexBuffer3D`, `Context3D`** need buffer allocation,
  upload from byte ranges, bindings and deletion, vertex array and attribute
  setup, and indexed triangle draws. Expose viewport, clear masks, depth and
  stencil state, scissor, blending and culling for those draws.
- **`Texture`, `RectangleTexture`, `CubeTexture`, `Context3D`** need texture
  allocation and deletion, face and mip uploads, compressed-format capability
  queries and compressed uploads for ATF, sampler parameters and mip
  generation. Expose framebuffer and renderbuffer attachment, completeness
  checks and readback for texture targets and `drawToBitmapData`.
- Bind the commands to the same context as the Flight SDL window and its
  render targets, with explicit release and failure behavior for stale handles
  or a different thread or context. A draw bracket should restore the GL
  bindings and raster state needed by Flight's subsequent 2D pass, including
  the framebuffer, vertex array, program, texture units, viewport and
  scissor. Provide a destination rectangle for presenting the resolved target
  or a fullscreen draw that honors the caller's viewport. This lets
  [`FlightSdlGlFrame`](../src/openfl/display/_internal/FlightSdlGlFrame.hx)
  place each Stage3D layer at its `x` and `y` before the display list.

Verify on HashLink and hxcpp in the Flight SDL GL window. Compile an authored
program, upload vertices, indices and a texture, draw indexed triangles into a
multisampled target, then resolve and place it in the screen pass before the
Flight 2D list. Check pixels inside and outside the triangles and under a 2D
overlay, plus a compressed texture upload on a device reporting that format.

## Window and Winit

- **`Screen`, `NativeWindow`, `Window`, `Stage`, `NativeApplication`**
  — Expose a typed connection from the SDL and Winit windows to the same
  Flight `AppWindow` capabilities, including resize and move notifications,
  monitor work areas and scale, and OS focus. `attachWindowFocus` needs
  the backend's focus capability and access to the output signals. The
  SDL GL screen target currently takes dimensions supplied by its caller.
- **`NativeWindow`, `NativeApplication`** — Support multiple windows on
  one Winit event loop, with per-window event routing and lifetime. The
  desktop profile creates one window per host and tries to create a new
  loop for each host. Winit permits one event loop per process. Closing
  one window must leave the remaining windows running.
- **`NativeWindow`, `Stage`** — Export Winit window controls to HL and
  hxcpp for position, size, bounds, minimum and maximum size, title,
  visibility, `alwaysInFront`, minimize, maximize, restore and activate.
  Expose fullscreen control for `Stage.displayState`. The generic
  `AppWindow` API already names many of these operations and needs the
  corresponding Winit capability carriers.
- **`NativeWindow`, `NativeApplication`** — Deliver close requests
  before native teardown and let Haxe veto a request with
  `preventDefault()` on the `Event.CLOSING` event. The Winit producer
  already honors a native listener's veto. Expose that callback and its
  return value to HL and hxcpp, and do the same for application quit
  requests used by `NativeApplication`.
- **`Stage`, `DisplayObject`, `DisplayObjectContainer`** — Expose the
  native `Scene2D` display root as a typed `FlightNode`, with an explicit
  borrowed or owned lifetime. `getScene2dRoot(node)` yields the containing
  scene. Stage needs the reverse projection to attach the display tree and
  focus manager. Bind the C API's `flight_free_scene2_d_ref` on HL and
  hxcpp for the owned scene reference, and expose its background setter.
- **`DisplayObject`, `DisplayObjectContainer`, `Sprite`, `Shape`** —
  Provide a managed owner for native `FlightNode` handles on HashLink.
  A Haxe display object can be detached and later reattached, and has no
  public disposal call. Its wrapper needs to retain the native node while
  reachable and release its reference on collection. Flight's explicit
  `FlightNode.free()` covers temporary aliases and callers with a known
  destruction point. The generated hxcpp handle is also a raw pointer
  with explicit release. hxcpp can register a finalizer on a Haxe owner,
  but the generated Flight binding supplies no such owner.
  Apply the same ownership contract to native effects and adjustments
  held by `BitmapFilter` subclasses, which have no public disposal method.
  HashLink exposes those handles as raw `hl.Bytes`. Inner shadow already
  has `createInnerShadowEffect` and `freeInnerShadowEffectRef` on both
  targets. Its filter wrapper needs managed release.
  `Font` needs the same managed lifetime for resources created by
  `createFontResource`. The native `freeFontResource` binding exists,
  and OpenFL's public `Font` has no disposal method.

## Input and focus

- **`Stage.focus`, `InteractiveObject`, `DisplayObjectContainer`** —
  Expose creation/release for `FocusManagerOptions` or provide a
  documented default-options constructor on HL/hxcpp. The C header exports
  `flight_create_focus_manager_options` and
  `flight_free_focus_manager_options`. The generated HL/hxcpp facades
  require the opaque options argument and lack those two functions. Add
  explicit programmatic focus
  independent of tab eligibility, including detached targets. Today
  `setFocusedNode` rejects a node with `isNodeFocusable == false`.
  OpenFL accepts focus on an object with `tabEnabled == false` and keeps
  existing focus when its tab eligibility changes. Provide tab-order
  controls that can exclude a container's descendants (`tabChildren`) and
  omit implicit indices when explicit ones are present. The adapter
  dispatches a cancellable key/mouse focus-change event before committing,
  then dispatches FocusEvent out followed by in with the related target
  and the new focus observable in both handlers. See the OpenFL
  [focus fixture](../test/fixtures/display/focus.json) for programmatic event
  order and eligibility behavior.
- **`SimpleButton`, `InteractiveObject`, `Mouse`** — Bind authored
  per-node cursor and hit area setters plus host cursor application so
  hover, hand cursors and custom button hit states use the scene graph.
- **`GameInputDevice`, `Multitouch`** — Provide device sample buffering
  and a maximum touch-contact count when the host can report one.

## App loop and rendering

- [Native desktop locale provider](flight-0.6-asks.md#native-desktop-locale-provider)

- **`Application`, `NativeApplication`, `Window`, `Stage`** — Expose
  usable native frame and lifecycle subscriptions over the existing app
  loop and host pump, with frame timing, resize-before-render ordering,
  teardown and listener-error routing. `DisplayObjectRenderer` also needs
  the per-node render callback to dispatch OpenFL's custom render events.
- **`Graphics`, `BitmapData`, `BitmapFilter` subclasses and `Shader`**
  — Expose shape command authoring for paths, fills, strokes and textured
  triangles, plus authored filter inputs and a render-effect runner.
  `DisplayObject` and `ColorMatrixFilter` need typed authoring for an
  RGBA scale/bias and a 20-coefficient color matrix and control of the
  adjustment stack when filters or transforms change.
  `flight_parse_shape_json` can already build a solid-filled shape that
  renders through SDL GL. Expose incremental edits to the existing shape
  node and a way to pass retained bitmap textures into paint commands so
  `Graphics` can preserve node identity and avoid reparsing its display list.
- **Native filter parameters (`BitmapFilter` subclasses)** — Bind typed
  constructors or setters for every authored parameter of blur, glow,
  drop and inner shadow, bevel, convolution and displacement effects.
  Include the convolution matrix, divisor and bias. At this pin, HL and
  hxcpp expose a zero-argument `createBlurEffect()` and omit setters such
  as `blurX` and `blurY`, even though the C header exposes the optional
  blur field accessors. OpenFL needs to apply its filter values at
  construction and after property changes.
- **`ColorTransform`** — Bind `flight_create_color_scale_bias`,
  `flight_free_color_scale_bias` and `flight_concat_color_scale_bias` on
  HL and hxcpp. The C ABI has these operations. The generated Haxe
  surface exposes `Single` fields. OpenFL needs an owned temporary with
  a matching release and Float64 channel operations.

## Image codecs and bitmap data

- **`Loader`, `BitmapData`, `Assets`** — Expose native image decode
  from encoded bytes and image reference resolution with completion or
  failure, plus the image/bitmap codec capabilities needed by those calls.
  Provide a synchronous bytes decode entry point where available.
  `Image.createImageResourceFromBitmap` already wraps existing pixels
  given a host capability. Document the encoded-byte and bitmap ownership
  handoff for decode and PNG/JPEG encode.
- **`BitmapData`, `Bitmap`, `Tile`, `Tileset`** — Expose dimensions,
  pixel/alpha metadata and content revision for imported bitmaps, and
  support shared region reads and mutation of the original bitmap for
  copy, draw and filter operations. Bind typed texture creation/upload from
  bitmap data with a documented share/release contract. `freeBitmapRef`
  is already exported.
- **`Bitmap`, `Tile`, `Tilemap`, `Tileset`** — Bind sampler assignment on
  a native texture created from a bitmap. The C ABI already supports
  assigning the bitmap source and selecting a pixel-space UV region.
  The native texture creation options have no usable sampler setter.
  Verify that two sprites share a bitmap while one uses nearest and the
  other linear filtering, including subregions of a tileset.
- **Owned `Texture2D` handles (`Bitmap`, `Tile`, `Tileset`,
  `RectangleTexture` and `Texture`)** — Bind the C API's
  `flight_free_texture2_d_ref` on HL and hxcpp. The previous
  `freeTexture2D` binding was removed. The C header specifies this release
  for caller-owned `Texture2D` results such as atlas-region textures.
  The generic `freeTextureRef` binding takes a separate `Texture` handle.

## Text and fonts

- **`TextField`, `StageText`, `StaticText`, `Font`** — Bind
  construction of RichText and TextLabel nodes, authored format values and
  ranges, and acquisition of a native shaper/measurement capability with
  font loading from bytes or path and font face registration. Layout and
  many text editing functions already exist, including `enableTextInput`
  and `getTextInputState`. Expose composition, selection/focus and
  change/link/scroll notification through Haxe callbacks.

## Audio and video

- **`Sound`, `SoundChannel`, `SoundMixer`** — Bind decode from
  embedded bytes and URL, with progress and failure delivery, and
  constructible play options for offset and repeats. Provide typed channel
  access for seek, stop, position, transforms, mixer volume and completion
  callbacks. Native buffer/resource construction, `playAudioResource` and
  desktop SDL mixer/device carriers cover parts of that route.
- **`Video`, `VideoTexture`** — Bind resource creation from a playable
  source, control and metadata, and expose frame-to-texture upload with
  explicit resource ownership.

## HTTP and sockets

- **`URLLoader`, `URLStream`, `FileReference`, `Sound`** — Provide an
  HTTP transport carrier to pair with the async request binding. Support
  cancel during transfer and streamed progress/readability distinct from
  terminal completion.
- **`Socket`** — Expose usable transport construction and connect, data,
  error and close subscriptions, with send/flush, close and listener
  teardown. A native `createSocket` declaration already exists.

## Filesystem, preferences, dialogs, clipboard and timers

- **`File`, `FileStream`, `FileReference`, `FileReferenceList`** —
  In addition to async completions, expose synchronous metadata and I/O
  for OpenFL's synchronous APIs, including byte ranges and explicit
  missing-path/error semantics. Filesystem path helpers and the SDL
  filesystem carrier are available.
- **`SharedObject`** — Expose preference read, write, delete and flush
  with clear key/scoping rules and failure status via the SDL carrier.
- **`File`, `FileStream`, `SharedObject`** — The SDL filesystem and
  preference carriers are gated to Unix. Add Windows support and verify
  the same service behavior on macOS and Linux.
- **`File`, `FileReference`, `FileReferenceList`** — Bind open-single,
  open-multiple, directory and save dialogs on the SDL carriers. Return
  selection or user cancellation and typed handles that can read or
  write the selected item. Include filter patterns and suggested name.
- **`Clipboard`, `System`** — Bind Haxe-callable clipboard read/write,
  format queries and clear using SDL's clipboard capabilities. OpenFL
  consumes plain text, HTML and RTF.
- **`Timer` and `Lib.setTimeout`/`Lib.setInterval`** — Bind scheduling and
  cancellation with a Haxe callback and context, including teardown while
  the timer is pending. Timer state/advance control and the SDL timer
  carrier are available.

## flight-hx generator defects

- **HashLink preferences (`SharedObject`)** — The generated
  `Preferences.setStorageItem` facade raises `Can't cast String to bytes`.
  Marshal the key and value as UTF-8 for the native call and verify a
  write/read round trip through the SDL preferences carrier.
- **ESM serialization (`ByteArray.writeObject`)** — In Flight ESM,
  `haxe.Serializer.run` fails on an anonymous object. The generated
  `ValueType.TObject` is an array without the `_hx_index` expected by
  Serializer. Stock Haxe JS passes the same repro. Align the generator
  and serializer enum representations and rerun the ByteArray fixture.
  [Reduced Serializer repro](flight-gaps.md#bytearray-at-flight-hx-b3a8d979)
- **ESM checked casts (`QName`, `utils/core`)** — With full DCE,
  `cast(value, Candidate)` fails in `$js_Boot.__instanceof` with
  `ReferenceError: $Bool is not defined`. The generator emits
  `case $Bool` without its declaration. Preserve the dependency under
  full DCE and compare the reduced cast against stock Haxe JS, which passes.
