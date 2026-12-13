# `openfl.display3D` and `Stage3D` behavior specification

Reference: OpenFL 9.5.2 under
`../haxelib/openfl/9,5,2/src/openfl/display3D/` and
`../haxelib/openfl/9,5,2/src/openfl/display/Stage3D.hx`. Adapter: the matching
`src/openfl/` paths. Private `_internal` GL/AGAL helpers are described only
where they determine a public result.

Legend:

- [x] The adapter preserves the observable OpenFL 9.5.2 behavior.
- [ ] An open adapter task with an assigned owner.

## `Stage3D`

- [x] `Stage` creates two distinct Stage3D layers eagerly on mobile builds and four on other
  builds. The constructor is private. The `display3d/eager-slots` fixture matches OpenFL 9.5.2
  under both the default and `mobile` compiler definitions.
- [x] A new instance has `context3D == null`, `visible == true`, and `x == y ==
  0`. `context3D` is externally read-only; `visible`, `x`, and `y` are mutable.
- [x] Fractional and clipped Stage3D layers match guarded 9.5.2 pixel placement at WebGL scales
  1 and 1.5 and SDL scale 1, including `SHOW_ALL` with `BOTTOM_RIGHT` alignment.
- [x] `requestContext3D` creates and publishes a public GL context asynchronously on WebGL and SDL
  GL. Evidence — [PublicDesktopStageProbe](../test/flight-app/PublicDesktopStageProbe.hx) and
  [Stage3DCompositionProbe](../test/harness/probes/Stage3DCompositionProbe.hx).
- [x] OpenFL keeps one pending request per slot. Request completion clears
  the pending flag before dispatch. Default SDL GL and WebGL follow guarded
  9.5.2. Both request methods report `STANDARD`, including an explicit standard
  request and matching vectors that omit standard. A live context receives
  another asynchronous `CONTEXT3D_CREATE` and keeps its resources.
  [Stage3D profile parity probe](../test/harness/probes/Stage3DProfileParityProbe.hx)
- [x] Winit WGPU preview selects the requested profile when supported.
  `requestContext3DMatchingProfiles` snapshots the vector and picks the
  highest supported entry. An incompatible request dispatches `ERROR`.
  [Winit profile probe](../test/display-smoke/src/NativeStage3DProfilesProbe.hx)
- [x] DOM mode acquires WebGL when Stage3D requests a context. It presents
  Stage3D behind the DOM display list and keeps that display list active
  during Stage3D context loss. Chromium checks a bottom-right-aligned Stage
  after window resize and context restoration. Guarded OpenFL 9.5.2 fails
  while constructing the DOM Stage3D context in the same Chromium build.
  [DOM Stage3D probe](../test/harness/probes/Stage3DDomProbe.hx)
- [x] Browser zoom preserves Stage3D layer placement and its logical size.
  Back buffers configured with `wantsBestResolutionOnBrowserZoom` resize
  before `BROWSER_ZOOM_CHANGE` listeners run. The zoom and best-resolution
  options scale independently. [Stage3D zoom probe](../test/harness/probes/Stage3DZoomProbe.hx)
- [x] Forced WebGL context loss clears the Stage3D slot and invalidates textures, buffers, and
  programs. Pending create notifications wait until the context returns. Stage3D creates a new
  context before the window's restored notification and presents it alongside the display list.
  Evidence — [Stage3DCompositionProbe](../test/harness/probes/Stage3DCompositionProbe.hx).
- [x] SDL GL loss disposes the old Stage3D contexts and invalidates their
  resources. After SDL replaces the context, pending Stage3D requests deliver
  `CONTEXT3D_CREATE` before the window's restored notification. A pending
  Stage invalidation renders after recovery.
  [Forced-loss smoke](../test/display-smoke/src/NativeStage3DLossSmoke.hx)
- [x] Winit reports real WGPU device loss and retires the frame renderer.
  Updates continue, and Stage keeps its pending render invalidation.
  [Forced-loss smoke](../test/display-smoke/src/NativeStage3DLossSmoke.hx)
- [ ] **Owner builder2.** Winit recovery needs a replacement device and
  surface configuration. The forced-loss smoke covers notification and renderer
  retirement. The Winit host still needs to replace the device, reconfigure the
  window surface and deliver the new capabilities before Stage3D can recover.
  Native WGPU commands and composition are also open.
  [Native loss probe](../test/display-smoke/src/NativeStage3DLossSmoke.hx) ·
  [Flight host gap](flight-gaps.md#native-render-context-loss)

## `Context3D`

### Construction and properties

- [x] Private `Context3D` construction wires the Stage3D GL command state and constant banks on
  WebGL and SDL. Evidence — [PublicDesktopStageProbe](../test/flight-app/PublicDesktopStageProbe.hx)
  and [NativeStage3DCommandsSmoke](../test/display-smoke/src/NativeStage3DCommandsSmoke.hx).
- [x] `supportsVideoTexture` is true only for `js && html5` in both sources.
- [x] `configureBackBuffer` allocates real GL targets and publishes their dimensions. Evidence —
  [PublicDesktopStageProbe](../test/flight-app/PublicDesktopStageProbe.hx) and
  [Stage3DCompositionProbe](../test/harness/probes/Stage3DCompositionProbe.hx).
- [x] `driverInfo` includes the GL vendor, version, renderer, and shading-language version.
  WebGL and SDL probes check the queried strings and disposal suffix. The `display3d/core`
  fixture captures the suffix appended on each disposal call against OpenFL 9.5.2.
- [x] SDL and WebGL report both axes of the current viewport limit. An oversized
  request throws `Error("Bad Input Size")` before allocation and preserves the
  active back buffer and its driver state. The pinned OpenFL 9.5.2 documentation
  specifies this error. The guarded HashLink implementation accepted the
  oversized dimensions at configuration time. Evidence — [PublicDesktopStageProbe](../test/flight-app/PublicDesktopStageProbe.hx)
  and [Stage3DCompositionProbe](../test/harness/probes/Stage3DCompositionProbe.hx).
- [ ] **Owner builder.** Compare undersized back buffers with a guarded Flash
  capture. The 9.5.2 documentation describes a 32-pixel minimum. The guarded
  HashLink reference accepted a 31-by-32 buffer. The Adobe projector is
  unavailable in the local test environment.
- [x] `profile` is externally read-only. Default GL contexts and unattached
  contexts report `STANDARD`. Winit WGPU preview requests default to `BASELINE` and choose from
  `BASELINE_EXTENDED`, `BASELINE`, and `BASELINE_CONSTRAINED` according to
  the available texture size. The selected profile survives recreation.
- [x] On the Winit preview, baseline and baseline constrained cap 2D texture axes at 2,048.
  Baseline extended permits 4,096 on either axis. Cubes cap at 1,024.
  Constrained contexts reject rectangle textures. GL reports its viewport
  limits for the back buffer. Winit reports the
  device texture limit. [Native profile probe](../test/display-smoke/src/NativeStage3DProfilesProbe.hx)
- [ ] **Owner builder.** Complete the shader and format capabilities needed to
  advertise the `STANDARD` family on Winit. The preview currently reports
  `ERROR` for those requests and for forced software mode. The host selects
  the renderer for `AUTO`.
- [x] `enableErrorChecking` is adapter-local mutable Boolean state defaulting to
  false in both public implementations.
- [x] `totalGPUMemory` uses dedicated minus available NVX memory in bytes and returns zero
  when the extension is unavailable. The browser probe supplies changing NVX values and
  both native smoke targets check the fallback on Mesa. Evidence —
  [Stage3DCompositionProbe](../test/harness/probes/Stage3DCompositionProbe.hx) and
  [NativeStage3DCommandsSmoke](../test/display-smoke/src/NativeStage3DCommandsSmoke.hx).

### Resource factories

- [x] `createProgram(format = AGAL)`, `createIndexBuffer(numIndices, usage =
  STATIC_DRAW)`, and `createVertexBuffer(numVertices, data32PerVertex, usage =
  STATIC_DRAW)` return private-constructed resource objects retaining their
  context, sizes/stride inputs, and format/usage intent.
- [x] `createTexture(width, height, format, optimizeForRenderToTexture,
  streamingLevels = 0)`, `createRectangleTexture(width, height, format,
  optimizeForRenderToTexture)`, and `createCubeTexture(size, format,
  optimizeForRenderToTexture, streamingLevels = 0)` return the corresponding
  texture subclasses. The adapter retains dimensions and options internally
  and creates a Flight texture handle. The
  [texture storage probe](../test/harness/probes/Stage3DTextureStorageProbe.hx)
  checks all three factories, optimized attachments and cube sizing.
- [x] `createVideoTexture()` returns a texture only on HTML5. Other targets throw
  `Error("Video textures are not supported on this platform")`, matching the guarded `display3d/core`
  fixture and the SDL Context3D probe.

### Back buffer, draw, and presentation commands

- [x] `clear` clears the active GL target. Evidence —
  [Stage3DCompositionProbe](../test/harness/probes/Stage3DCompositionProbe.hx) and
  [NativeStage3DCommandsSmoke](../test/display-smoke/src/NativeStage3DCommandsSmoke.hx).
- [x] `configureBackBuffer` allocates GL front/back buffers and supports multisample resolve.
  Device-scale edge cases remain tracked separately. Evidence —
  [Stage3DCompositionProbe](../test/harness/probes/Stage3DCompositionProbe.hx) and
  [NativeStage3DCommandsSmoke](../test/display-smoke/src/NativeStage3DCommandsSmoke.hx).
- [x] Indexed GL drawing uses the bound program, vertex layout, constants, and index data. Evidence
  — [Stage3DCompositionProbe](../test/harness/probes/Stage3DCompositionProbe.hx) and
  [NativeStage3DCommandsSmoke](../test/display-smoke/src/NativeStage3DCommandsSmoke.hx).
- [x] `present` swaps the Stage3D buffers and composites with the display list. A depth-only
  clear leaves the next presented color transparent, matching OpenFL 9.5.2. Evidence —
  [Stage3DCompositionProbe](../test/harness/probes/Stage3DCompositionProbe.hx) and
  [NativeStage3DCommandsSmoke](../test/display-smoke/src/NativeStage3DCommandsSmoke.hx).
- [x] `drawToBitmapData` reads Stage3D pixels into a Flight bitmap, including source rectangles and
  destination placement in the GL probes. Evidence —
  [Stage3DCompositionProbe](../test/harness/probes/Stage3DCompositionProbe.hx) and
  [PublicDesktopStageProbe](../test/flight-app/PublicDesktopStageProbe.hx).
- [x] Explicit disposal releases that context's buffers, textures, linked
  programs and render attachments on a shared GL device. An active
  `CONTEXT3D_CREATE` listener receives a new context asynchronously with the
  default `recreate` setting. Passing `false` leaves the layer empty. Flight
  follows the documented Stage3D behavior. OpenFL 9.5.2 leaves related buffers
  to individual disposal and ignores `recreate` here.
  [Context lifetime probe](../test/harness/probes/Stage3DContextLifetimeProbe.hx)
- [x] Resources retained from a lost WebGL context cannot affect the recreated
  context's rendering. The
  [composition probe](../test/harness/probes/Stage3DCompositionProbe.hx)
  checks invalidated texture, buffer and program handles and attempts to draw
  with the old buffers and program after recovery.

### Pipeline state and binding commands

The WebGL and SDL GL paths bind Context3D render state. The remaining checks compare deferred state, validation, and backend coverage.

- [x] The last pending blend settings apply to both RGB and alpha at draw time.
  Invalid factors report `IllegalOperationError` when drawing. Guarded HashLink,
  Chromium, and Flight SDL GLX/EGL agree on framebuffer blend results within
  one byte of driver rounding. [Pipeline state probe](../test/harness/probes/Stage3DPipelineStateProbe.hx)
- [x] Each color-mask channel can be enabled independently on WebGL. The SDL
  cube-face probe verifies that clear writes all channels and the next draw
  applies the selected mask on the current attachment. Evidence —
  [Stage3DCompositionProbe](../test/harness/probes/Stage3DCompositionProbe.hx) and
  [NativeStage3DCommandsSmoke](../test/display-smoke/src/NativeStage3DCommandsSmoke.hx).
- [x] AGAL winding agrees with the guarded reference for front, back, both,
  and no culling on the back buffer and a render texture. An invalid face
  reports `IllegalOperationError` when drawing.
  [Pipeline state probe](../test/harness/probes/Stage3DPipelineStateProbe.hx)
- [x] The back buffer and render textures apply all eight depth compare modes
  and independently control depth writes. An invalid compare mode reports
  `IllegalOperationError` when drawing.
  [Pipeline state probe](../test/harness/probes/Stage3DPipelineStateProbe.hx)
- [x] `setProgram` binds a linked AGAL/GLSL program on the tested GL paths. Evidence —
  [Stage3DCompositionProbe](../test/harness/probes/Stage3DCompositionProbe.hx) and
  [NativeStage3DCommandsSmoke](../test/display-smoke/src/NativeStage3DCommandsSmoke.hx).
- [x] AGAL ByteArray register uploads match the measured OpenFL 9.5.2 word-aligned offsets,
  zero and inferred counts, and unchanged source cursor. Chromium also verifies that an
  underfilled inferred upload overwrites the previous register. Both GL probes verify
  normal and transposed matrix uploads. Evidence —
  [Stage3DCompositionProbe](../test/harness/probes/Stage3DCompositionProbe.hx) and
  [NativeStage3DCommandsSmoke](../test/display-smoke/src/NativeStage3DCommandsSmoke.hx).
- [x] Cube render targets retain each face and preserve the previous back buffer. WebGL
  verifies the optional depth and stencil attachments. Native SDL verifies that depth
  and stencil each reject a draw when enabled. Cube targets stay single-sampled for a
  nonzero `antiAlias` argument, matching OpenFL 9.5.2. Evidence —
  [Stage3DCompositionProbe](../test/harness/probes/Stage3DCompositionProbe.hx) and
  [NativeStage3DCommandsSmoke](../test/display-smoke/src/NativeStage3DCommandsSmoke.hx).
- [x] Two sampler slots retain independent wrap and filter settings on distinct
  textures. Clearing one slot leaves the other visible. An AGAL `ignoresampler`
  instruction inherits the slot's state. Switching back to authored sampling
  reapplies the program defaults. Flight uses the advertised anisotropy limit
  on SDL and Chromium. The guarded Chromium backend leaves anisotropy disabled.
  [Texture upload and sampler probe](../test/harness/probes/Stage3DTextureUploadProbe.hx)
- [x] WebGL scissor copies the input rectangle, clips at the texture edge, clears across the
  full target, and disables clipping when requested after returning to the back buffer.
  Fractional coordinates scale before rounding for a best-resolution buffer at DPR 1 and 2.
  Evidence — [Stage3DCompositionProbe](../test/harness/probes/Stage3DCompositionProbe.hx).
- [x] Front and back stencil operations update the selected bits after a pass,
  stencil failure, or depth failure. The test switches a render texture to
  color-only and checks that the back buffer still applies depth and stencil.
  [Pipeline state probe](../test/harness/probes/Stage3DPipelineStateProbe.hx)
- [x] `setTextureAt` binds the texture used by the SDL mipmapped sample and the required AS3 Camera
  and Mipmap projects. Evidence —
  [NativeStage3DCommandsSmoke](../test/display-smoke/src/NativeStage3DCommandsSmoke.hx) and [Flight
  app gate](../test/flight-app/gate.sh).
- [x] `setVertexBufferAt` binds a vertex layout for indexed drawing. Unusual formats and invalid
  inputs remain tracked separately. Evidence —
  [NativeStage3DCommandsSmoke](../test/display-smoke/src/NativeStage3DCommandsSmoke.hx) and
  [Stage3DCompositionProbe](../test/harness/probes/Stage3DCompositionProbe.hx).
- [x] `setFillMode` is not part of the OpenFL 9.5.2 `Context3D` surface and the
  adapter correctly does not add it.

## Programs and buffers

### `Program3D`

- [x] Unuploaded programs have no GL name or shader reflection. Flight releases
  failed shader and program allocations and retains the earlier linked program
  when a replacement fails. The guarded 9.5.2 replacement discards its earlier
  program reference and leaves that name alive in the driver.
  [Program probe](../test/harness/probes/Stage3DProgramProbe.hx)
- [x] For AGAL, `getAttributeIndex("vaN")` and `getConstantIndex("vcN"|"fcN")` return
  `Std.parseInt(N)`. A guarded `display3d/core` capture verifies the numeric values and the null
  result for matching prefixes with malformed suffixes.
- [x] GLSL binds the OpenFL position attribute to location zero. Reflection
  uses declared constant names, skips sampler names, and returns the driver
  location for active uniforms. An optimized-out declared uniform returns the
  native missing-location sentinel or WebGL null. Flight reports `-1` for
  optimized-out attributes. The guarded HashLink reference can throw while
  recording those attributes. [Program probe](../test/harness/probes/Stage3DProgramProbe.hx)
- [x] AGAL bytecode and authored GLSL compile into linked programs on the GL paths. Evidence —
  [NativeStage3DCommandsSmoke](../test/display-smoke/src/NativeStage3DCommandsSmoke.hx) and
  [Stage3DCompositionProbe](../test/harness/probes/Stage3DCompositionProbe.hx).
- [x] Winit compiles authored GLSL through Naga and checks compatible stage
  interfaces before replacing a program. Active named uniforms receive
  program-local integer locations. These locations support mat4 uploads.
  Authored samplers use texture unit zero. Explicit vertex locations and
  legacy position binding carry through to indexed drawing.
  [Native GLSL probe](../test/display-smoke/src/NativeStage3DGLSLProbe.hx)
- [x] Flight releases temporary shaders after link and deletes the GL program
  on disposal. Repeated disposal clears reflection and leaves the driver
  error state unchanged. [Program probe](../test/harness/probes/Stage3DProgramProbe.hx)

### `IndexBuffer3D` and `VertexBuffer3D`

- [x] The public index and vertex buffer factories allocate GL buffers on WebGL and SDL. Evidence —
  [PublicDesktopStageProbe](../test/flight-app/PublicDesktopStageProbe.hx) and
  [Stage3DCompositionProbe](../test/harness/probes/Stage3DCompositionProbe.hx).
- [x] Buffer disposal is safe to repeat. The SDL probe draws with a disposed vertex buffer still
  bound and observes no GL error. Chromium verifies recovery with buffer handles from the lost context.
- [x] Stage3D buffer uploads match OpenFL 9.5.2 for nonzero ByteArray offsets,
  vertex stride, typed subviews, ignored `byteLength`, and dynamic GPU usage.
  Null vectors and typed arrays preserve the previous GPU data. A shorter
  vector upload overwrites the start of its reusable array and uploads the
  earlier tail with it. The guarded HashLink and Chromium captures and the
  Flight SDL GLX/EGL and Chromium probes verify the bytes read from the GPU.
  [Buffer upload probe](../test/harness/probes/Stage3DBufferUploadProbe.hx)
- [x] Null ByteArrays and negative, unaligned, or out-of-bounds source ranges
  fail before changing the buffer. Flight reports the documented `TypeError`
  and `RangeError` types across both GL paths and rejects offset and count
  overflow. Guarded HashLink and Chromium reject the same inputs with their
  typed-array constructor errors.
  [Buffer upload probe](../test/harness/probes/Stage3DBufferUploadProbe.hx)

## Textures

### Shared `TextureBase`

- [x] Disposing a texture releases its framebuffer, depth/stencil attachment,
  and companion alpha texture. Repeating disposal leaves the GL error state
  unchanged. [Texture storage probe](../test/harness/probes/Stage3DTextureStorageProbe.hx)
- [x] Reallocating a texture for a cleared slot reapplies that slot's filter and
  wrap state. [Texture upload and sampler probe](../test/harness/probes/Stage3DTextureUploadProbe.hx)

### `Texture`, `RectangleTexture`, and `CubeTexture`

- [x] The guarded texture factories use the backend's default uncompressed
  format. Optimized 2D and rectangle textures reserve complete framebuffers
  with depth and stencil at creation. Regular 2D textures and all cube
  textures allocate their framebuffer on demand. Flight preserves the calling
  GL read, draw, and renderbuffer bindings while preparing optimized storage.
  [Texture storage probe](../test/harness/probes/Stage3DTextureStorageProbe.hx)
- [x] Bitmap uploads crop or pad to fit a 2D mip level. A null bitmap leaves
  the current pixels intact. Cube bitmap uploads reject invalid faces. A
  mipmapped sampler generates the smaller levels from the base image.
  [Texture upload and sampler probe](../test/harness/probes/Stage3DTextureUploadProbe.hx)
- [x] ByteArray offsets, typed subviews, non-square mip dimensions, rectangle
  storage, and all six cube faces are checked with GPU readback. Flight rejects
  short input using the logical ByteArray or view length. The async ATF path
  emits `TEXTURE_READY` after uploading. Flight SDL, Flight Chromium, and the
  guarded Chromium backend sample the DXT1 block. The guarded Linux HashLink
  backend signals readiness and samples black for the same block.
  [Texture upload and sampler probe](../test/harness/probes/Stage3DTextureUploadProbe.hx)
- [x] [NativeStage3DCommandsSmoke](../test/display-smoke/src/NativeStage3DCommandsSmoke.hx)
  verifies nonzero ATF offsets and distinct DXT1 cube faces on SDL GLX and EGL.
- [x] On Winit with BC texture support, the registered compressed-image
  resolver accepts a single-face BC1 ATF. A six-face ATF returns no image
  through that resolver. The direct WGPU container upload samples all six
  faces in the same order and colors as the public SDL Stage3D upload.
  [BC1 verification and Winit Stage3D gap](flight-gaps.md#carried-openfl-stage3d-implementation)
- [x] The [composition probe](../test/harness/probes/Stage3DCompositionProbe.hx)
  renders selected cube faces. The [pipeline probe](../test/harness/probes/Stage3DPipelineStateProbe.hx)
  switches a rectangle texture between depth/stencil and color-only rendering
  and verifies the back-buffer state on return.

### `VideoTexture`

- [x] HTML5 `VideoTexture` publishes dimensions with `TEXTURE_READY`, including
  a deferred event when attaching a stream with a decoded frame. A stream
  that becomes playable reports new frames until the texture consumes that
  frame time. The OpenFL 9.5.2 event and upload capture matches the Flight
  browser bundle. The browser gate checks two sampled canvas video frames.
- [x] Native `Context3D.supportsVideoTexture` is false. The factory throws
  `Error("Video textures are not supported on this platform")`, matching the
  `display3d/core` reference fixture and the live SDL Context3D probe.
- [x] `attachNetStream(null)` detaches the old association. Adapter
  `dispose()` clears the stream and releases the texture's borrowed video
  resource. Neither operation changes the NetStream's source. Detaching
  retains the last published dimensions and clears the sampled texture.

## Context3D value types

- [x] Except for `Context3DClearMask`, non-`openfljs` value types are nullable
  integer-backed abstracts with private string conversion; `openfljs` uses the
  strings directly. Unknown strings map to null. Public string values are:

  - `Context3DBlendFactor`: `destinationAlpha`, `destinationColor`, `one`,
    `oneMinusDestinationAlpha`, `oneMinusDestinationColor`,
    `oneMinusSourceAlpha`, `oneMinusSourceColor`, `sourceAlpha`, `sourceColor`,
    `zero`.
  - `Context3DBufferUsage`: `dynamicDraw`, `staticDraw`.
  - `Context3DCompareMode`: `always`, `equal`, `greater`, `greaterEqual`,
    `less`, `lessEqual`, `never`, `notEqual`.
  - `Context3DMipFilter`: `miplinear`, `mipnearest`, `mipnone`.
  - `Context3DProfile`: `baseline`, `baselineConstrained`, `baselineExtended`,
    `standard`, `standardConstrained`, `standardExtended`.
  - `Context3DProgramFormat`: `agal`, `glsl`.
  - `Context3DProgramType`: `fragment`, `vertex`.
  - `Context3DRenderMode`: `auto`, `software`.
  - `Context3DStencilAction`: `decrementSaturate`, `decrementWrap`,
    `incrementSaturate`, `incrementWrap`, `invert`, `keep`, `set`, `zero`.
  - `Context3DTextureFilter`: `anisotropic16x`, `anisotropic2x`,
    `anisotropic4x`, `anisotropic8x`, `linear`, `nearest`.
  - `Context3DTextureFormat`: `bgrPacked565`, `bgra`, `bgraPacked4444`,
    `compressed`, `compressedAlpha`, `rgbaHalfFloat`.
  - `Context3DTriangleFace`: `back`, `front`, `frontAndBack`, `none`.
  - `Context3DVertexBufferFormat`: `bytes4`, `float1`, `float2`, `float3`,
    `float4`.
  - `Context3DWrapMode`: `clamp`, `clamp_u_repeat_v`, `repeat`,
    `repeat_u_clamp_v`.
- [x] `Context3DClearMask` is a UInt bit mask:
  `COLOR = 0x01`, `DEPTH = 0x02`, `STENCIL = 0x04`, and `ALL = 0x07`.
  The [display3d/core scenario](../test/harness/src/harness/scenarios/Display3DScenario.hx)
  captures the mask values and public abstract strings.
- [x] The integer-backed Stage3D value types carry OpenFL's explicit nullable
  equality and inequality overloads for C#. The guarded operator bodies
  passed Haxe interpreter checks for equal values, unequal values, and nulls.
  C# code generation remains unverified because the local Haxe installation
  lacks `hxcs`.
