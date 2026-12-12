# Remaining compatibility work

The full paired AS3 gate scored 24/24 for Flight and 17/24 for OpenFL
9.5.2 with Starling 2.8 scored on main-menu construction after asset loading.
Unmodified AS3 Flixel Mode also passed through Chromium state creation. The
rerun used samples at `4e8ce1f8` and generator at `464dab5e`, now recorded
with archive hashes in the [source pins](../test/harness/vendored-sources.json).
The earlier gate record did not capture those two revisions.

1. **Starling 2.8 startup.** The focused Chromium gate passes root
   creation with the Royale XML reflection bridge and E4X iteration
   overlay. The overlay's browser probe covers filters, descendants,
   attributes, children, wildcard children, and typed method results.
   The Embed classes pass Royale `is Class`, construction and reflection.
   The canonical npm Dictionary and AS3 operations pass the paired probe.
   With the standalone npm timers forwarding rest arguments, Starling
   completes its startup asset queue and constructs the main menu in
   Chromium.

   Indexed npm ByteArray access restored Starling's vertex alpha. The
   optional Chromium exercise matches 140 of 140 background samples and
   passes every button texture, caption and driver label check. Mouse and
   touch each open, render, and return from all 12 scenes. The Stage
   routes browser contacts and emits compatible mouse events for the
   primary contact. The Back probe clicks above Starling's gesture margin.
   Chromium touch emulation reports one touch point. OpenFL reports
   `supportsCursor=true`, `supportsTouchEvents=false`, and
   `inputMode=touchPoint`. The scene walk covers touch-driven browser
   input through the compatible primary mouse sequence.

   The Royale bridge resolves public AS3 accessors emitted on class
   prototypes. Sprite 3D renders and returns to the menu on both input
   routes, including the `rotationX` tween.

   The pinned menu captions use Verdana. The TextFields scene exercises
   Desyrel. Its capital-I matches the atlas when the exercise compares
   the glyph's actual colors and the background through its transparent
   pixels. Benchmark now renders its first frame after the ByteArray
   default and zlib padding fixes. The pinned web menu contains no video
   entry.
2. **Mode compiler profile.** Royale class reflection and the browser stage
   bootstrap clear the previous state creation failure. The stock OpenFL npm
   reference previously stopped at its missing Embed runtime helper.

   The strict diagnostic reports four unqualified reads. The pinned archive
   contains no original compiler settings or built SWF.

   ```text
   FlxObject.as:690    while(i < length)
   FlxObject.as:741    while(i < length)
   FlxTilemap.as:828   while(i < length)
   FlxTilemap.as:870   while(i < length)
   ```

   The non-strict overlay checks these comparison operands. It reads a
   dynamic instance member when present and throws `ReferenceError` when
   the lookup fails. Chromium verified both cases with an iframe present.
   A non-strict SWF probe emitted AVM2 `getlex`. Its specified behavior
   is to throw when the scope lookup fails.
   [Mode source](https://github.com/AdamAtomic/Mode) · [Adobe AVM2 overview](https://jmendeth.com/snapshot/4d9475cfb10af8142e331551dc9b91e1217dc8c6/media/2014-05-17-reverse-engineering-flash/avm2overview.pdf#page=63)
3. **integration, font subsetting.** The browser receives full fonts when
   metadata specifies `unicodeRange`. The pinned AS3 Mode and Flixel source
   archives contain no `unicodeRange` embed. Flixel’s font embed requests
   the full Nokia face. The separate `EmbeddedFontProbe` exercises
   `U+0041-005A` and is the local verification entry point.
Use the pinned archive and the command in the
[Royale acceptance guide](../scripts/npm/README.md) to reproduce the score.

## Lime 8.3.2 public API

The hxcpp signature snapshot has 6,042 declarations. The `--lime-api` report
tracks matches against the entire snapshot by owner.

| Owner | lime-flight present | Lime 8.3.2 expected |
| --- | ---: | ---: |
| builder | 3594 | 3594 |
| builder2 | 800 | 801 |
| builder3 | 1250 | 1259 |
| integration | 388 | 388 |

The 388 integration matches are vendored tool signatures. Runtime tooling checks
separately cover whether the CLI can compile and run a project.

The JavaScript audit matches all 1,986 declarations for builder,
772 of 773 for builder2, 1,177 of 1,184 for builder3, and all 388 for integration.
All 281 declarations in `lime.math` and the Image, ImageBuffer, ImageChannel,
ImageFileFormat, ImageType and PixelFormat group match on HashLink, hxcpp and
JavaScript. The pinned Lime and Flight HashLink math and image probes pass.

Lime `Application` forwards primary-window activation, deactivation, mouse
entry and exit, exposure, minimization, restore, file drops, and text
composition from the shared window. The device orientation reads the browser
screen and reports `UNKNOWN` on the pinned Linux desktop target, matching Lime.
The display and device orientation events add two matches per profile. The SDL
host relays display rotation with Lime's zero-based display index. The browser
reports orientation through the getter and leaves the events available to
listeners, matching the pinned HTML5 backend.
`System.allowScreenTimeout` adds one match per profile. It reads and updates the
desktop SDL screen saver setting and exposes Lime's `true` getter on HTML5.
`SystemDirectory` adds one match per profile. Lime caches system directory
lookups and resolves the Linux HashLink executable directory from the running
process. Browser directory getters return null.
`Sensor` and `SensorType` add seven matches per profile. Lime and OpenFL use
the same browser motion stream, verified with HaxeFlixel 6.2.1 acceleration
updates and the pinned desktop sensor registry.
The vendored publishing tools have the Lime OAuth client, consumer, protocol
identifiers and token types. Guarded Lime and Flight agree in eval and Chromium.
Lime `HTTPRequest` restores the common request interface and adds 17 matches
per profile. Paired loopback checks cover upload content types, explicit header
precedence, native User-Agent, browser response charset and byte-order marks,
and unchanged binary response bytes.
The typed request error response adds four matches per profile. In Chromium,
explicit cancellation and timeouts return Lime's status zero and empty text
result, preserve null binary data, and expose empty headers when requested.
Lime `CFFI` and `System.load` expose application extension primitives through
the Haxe runtime. The hxcpp probe loads a fixture extension eagerly, lazily,
and through its Prime entry point. The failure probe covers missing libraries
and symbols on hxcpp and Neko, including cached and lazy loads. Enabled requests
for the reserved Lime backend name report unavailable primitives.
On hxcpp, `CFFIPointer.get()` exposes the address of an extension handle.
Flight-managed handles retain their own identity. Portable JNI adds 27
declaration matches per profile, with paired checks for reflected invocation,
disabled Java fields and methods, and dispatch onto Haxe's main thread. The
active Android JNI backend still requires Android host integration.
The HarfBuzz value types and Haxe 4 `UTF8String` alias add 200 matching declarations
on both hxcpp and JavaScript. Their values and Unicode code-point behavior pass
on hxcpp, Chromium, and eval.
Lime `DataView` matches the pinned native and Chromium view behavior.
`HBSet` matches native set operations, complements and iteration, with the
pinned disabled results in Chromium. Together these add 44 hxcpp and 41
JavaScript declaration matches.
The cURL value types, `System.embed`, and `FileWatcher` add 14 hxcpp matches
and 15 JavaScript matches. The focused browser probes cover the embed
configuration and disabled watcher, and the native watcher probe covers
directory addition, moves, deletion and subscription removal.
`CURL`, `CURLMulti` and `CURLMultiMessage` add 35 matches per profile. The
loopback probe exercises binary body delivery, per-header callbacks, transfer
totals, multi-handle completion identity, and independent cloned uploads.
`HBBlob`, `HBLanguage`, and browser `DataPointer` conversions add 12 hxcpp
matches and 22 JavaScript matches. The native blob probe covers immutable
views, duplicate ownership and normalized language tags. Chromium retains
the pinned disabled results.
The native `DataPointer` conversions retain the source bytes and capture the
byte offset when a `BytePointer` is converted. Zero addresses stay zero under
arithmetic. This restores six native declaration matches. The `Bytes` adapters
name `haxe.io.Bytes` directly, restoring two matches per profile while keeping
native and browser storage sharing and eval's copy behavior.
Native `DataPointer` adds two hxcpp declaration matches through extension
handles and typed `cpp.Pointer` conversions. Native byte copies and HarfBuzz
blobs use those addresses and retain the originating extension handle when
borrowing storage.
`HBFace` adds seven matches on each profile. Its native probe covers a
standalone font, indexed faces in a TrueType collection, metadata overrides,
and the shared empty face.
`HBBuffer` adds 27 matches on both profiles. The native probes cover code
points, UTF-8 and UTF-16 cluster offsets, direction and script detection,
cluster ordering, and reset behavior.
`HBFont`, `HBFTFont` and `HB.shape` add 22 matches on both profiles. Guarded
Lime and Flight agree on HarfBuzz ligature glyphs and metrics, explicit RTL
clusters, subfont scaling and FreeType load flags.
`ObjectPool` adds 12 matches per profile. Lime and OpenFL callers use the
Lime implementation in the paired build, with guarded parity for capacity,
removal and reuse on HashLink, hxcpp, Chromium and eval.
The audit reads members of shared Lime aliases from their target declarations.
This accounts for 45 existing matches on each profile across `Future`,
`Promise`, `KeyCode`, `KeyModifier` and `ScanCode`, plus their five type
declarations. The diff records the alias declarations. The audit also reads ten
existing members of `Event` from its generic-build template. Compile-time
inspection confirms that the alias resolves to the shared typed event and
exposes the same generated public fields as Lime. The paired async probe
verifies typed dispatch, cancellation, progress and completion.

The remaining builder3 rows account for all nine hxcpp and seven JavaScript
differences in the Lime 8.3.2 declaration audit.

| Declaration | Profiles | Why Flight differs |
| --- | --- | --- |
| `lime.app.Event` | hxcpp, JS | Flight's generic-build macro aliases the shared typed event used by Lime and OpenFL. The paired async probe checks the generated public surface and dispatch. |
| `lime.app.Future.ofEvents` | hxcpp, JS | The completion parameter accepts the typed event's `add` method structurally. This lets callers pass concrete event specializations generated by Haxe. The error and progress parameters retain their event types. |
| `lime.app.Application.ApplicationBackend` | hxcpp, JS | Flight binds its application lifecycle to the shared `WindowHost`, including hosts opened through OpenFL. The private stock alias points to Lime's target-specific application backend. |
| `lime.ui.Window.WindowBackend` | hxcpp, JS | Flight delegates the window to the shared `WindowHost` interface. Its desktop and browser implementations own the real windows and events for both front ends. |
| `lime.net.HTTPRequest.HTTPRequestBackend` | hxcpp, JS | Flight uses the shared native URL request or browser network host. The common request owns cancellation and response settlement, so the private stock backend alias is unnecessary. |
| `lime.net.HTTPRequest._HTTPRequest_Bytes.load` | hxcpp, JS | The binary specialization inherits the common `load` and supplies its byte response conversion. The typed binary result is covered by the HTTP probe. |
| `lime.net.HTTPRequest._HTTPRequest_String.load` | hxcpp, JS | The text specialization inherits the same `load` and supplies string decoding. The HTTP probe covers string results and custom converters. |
| `lime.utils.DataPointer` | hxcpp | Flight's backing object keeps byte storage or an extension handle alive and preserves offsets. The public conversion and arithmetic paths also support numeric buffer offsets and raw extension addresses. |
| `lime.utils.DataPointer.DataPointerType` | hxcpp | The private stock alias describes the `Float` representation. Flight keeps the backing object and exposes numeric conversion to `Float` at the public boundary. |

The native OpenGL ES and WebGL 2 context views expose the pinned Lime constants
and forward supported methods to the window's shared OpenGL context. Separate
blend equations, factors, and constant color use the same context and retain
their types on readback. `LimeNativeGLSmoke` exercises these declarations on
SDL GLX and EGL under HashLink and hxcpp and against guarded Lime 8.3.2.
The same probe verifies fractional depth clear and range values, independent
front and back stencil state, and sampler ownership and typed parameter queries.
It also draws inside a native occlusion query and verifies query identity across
the context views, typed result retrieval, and bounded pointer output. The
desktop GL check verifies that CPU readback preserves a bound query buffer.
The native graphics views accept scalar, vector, and matrix uniform uploads.
The probe renders with floating-point, signed, and unsigned data, including
vector arrays and rectangular matrices. Native pointer counts and typed matrix
views are checked before the driver reads their source bytes.
The framebuffer probe routes three draw attachments, reads normalized,
signed, and unsigned results, and blits a selected source to a second
framebuffer. It also exercises a depth/stencil clear and rejects a short
color source view.
The texture probe copies framebuffer pixels into mutable and immutable
2D textures and separate layers of a texture array. It verifies layer and
renderbuffer queries and reads back each selected attachment.
The texture upload checks exercise 2D row alignment, 3D image strides,
typed-view byte ranges, and offsets into bound pixel unpack buffers.
Compressed texture checks sample ETC2 colors after 2D and array-layer uploads
with typed views and pixel unpack buffer offsets.
The public framebuffer readback checks verify packed row offsets,
destination view bounds, and writes to bound pixel pack buffers.
The shader probe round-trips source, validates a linked program, and
checks typed status output. Shader precision uses the OpenGL ES driver
query and returns null for the guarded Lime desktop profile.
The native fence probe verifies 64-bit waits, context ownership, and
deletion. Flight reads typed fence status from the driver. Pinned Lime 8.3.2
leaves native fence parameter queries unimplemented.
The transform feedback probe checks an indexed buffer range, linked varying
metadata, pause and resume, and copies of the two captured vertices.
The native capability probe checks driver and indexed extension strings,
linked fragment output locations, and renderbuffer sample-count queries.
The typed state probe checks Boolean, float, integer, and 64-bit values
at byte offsets, indexed buffer identity and ranges, and variable-length
compressed texture format lists.
Vertex attribute checks cover floating, signed, and unsigned current values
and both vertex buffer pointer formats. Flight verifies offset queries.
The pinned Lime HashLink pointer query raises SIGSEGV.
Uniform block checks cover names, bindings, std140 offsets, active indices,
and stage references from the linked program.
Uniform value checks read rectangular matrices, array elements, and scalar
and vector values while preserving destination sentinels.
The program binary probe serializes a linked program, loads its bytes from
an offset, and checks the restored link status and fragment output.
The buffer mapping probe checks mapped ranges, typed size and map queries, and
the bytes written through a mapping. Flight also checks that unmapping, replacing
storage, deleting a buffer, and closing its context invalidate borrowed views.
Context, texture, and framebuffer checks cover creation attributes, generated
object names, typed texture values, and attachment invalidation.
On HTML5, the Cairo facade matches the disabled native backend in Lime 8.3.2.
The guarded Chromium probe covers context and font defaults, surface and
pattern results, and image pixels after drawing calls.
The guarded WebGL 2 probe verifies typed query, sampler, fence, transform
feedback, and vertex array handles through creation, use, and deletion.
Lime and OpenFL share the same public render context on borrowed windows.
The shared-window probe checks native Cairo surface replacement on resize,
browser Canvas2D and DOM handles, and WebGL loss and restoration.
The native GL probe checks that OpenGL, OpenGL ES 2 and 3, and both WebGL
views expose the same driver limits and that the ES 2 view reports GL strings.

The builder2 Lime audit matches 772 of 773 JavaScript declarations. The
separately assigned Window and FileDialog declarations are counted in the
builder3 total. Window placement, system cursors and FileDialog now use shared
host adapters. `Window.readPixels` supports browser canvases, SDL GL, borrowed
Cairo surfaces, and presented WGPU frames of borrowed Winit windows. The
Winit adapter retains an 8-bit GPU copy and reads the requested area on
demand. Standalone Winit exposes a `CUSTOM` context without a render API, so
its window has no submitted frame to capture.
`Window.opacity` queries and changes a live SDL window or the X11 compositor
property of a Winit window. Winit opacity on other window systems needs a
platform-specific provider.

Lime uses the full backing image for `Window.setIcon`. The browser updates the
favicon. SDL and Winit pass the icon to the OS. `Window.mouseLock` on SDL reads
and sets relative mouse mode on that window. Winit uses native cursor lock
where available. On X11 it combines confinement with raw device motion so the
relative deltas continue at the window edge. The Lime HTML5 getter reports
false, as in 8.3.2.
Lime queries the display mode lists through SDL and Winit and remembers the
selected fullscreen mode for each window. Winit applies the selection through
exclusive fullscreen on platforms that support it. Wayland window mode
selection needs a compositor capability.
Lime's native `onTextEdit` preserves SDL selection ranges and converts
Winit's UTF-8 byte ranges to character positions. `onDropFile` receives native
path strings through the window overlay and a `FileList` in HTML5. SDL
window notifications include visibility, exposure, placement, focus, and
application activation. Winit forwards application suspend and resume and
native focus. On X11, Winit observes actual map, unmap, expose, and window
manager state transitions. Window manager reparenting preserves the visibility
and placement state. Other Winit window systems still need native visibility,
exposure, and placement providers.

The media surface now includes the pinned EFX enums, Vorbis return codes and
deprecated OpenAL context constructors. Browser `getProcAddress` queries
return null on both Lime surfaces, matching guarded Chromium. Guarded native
Lime resolves a known OpenAL symbol to an address and returns zero for an
unknown name. Native Flight still needs callable OpenAL entry points
corresponding to its logical handles. The private `AudioSourceBackend` typedef
accounts for the remaining JavaScript audit entry.

1. **HaxeFlixel HTML5 acceptance.** The unmodified FlxInvaders 3.3.1 demo
   with HaxeFlixel 6.2.1 passes the Chromium artwork gate on stock and Flight.
   The gate checks all five alien sprite colors and silhouettes plus the
   embedded welcome text in PlayState. Manifest fonts register under the full
   face name used by the stock Lime asset template.
   The unmodified Mode demo also builds and passes the Chromium artwork gate.
   The HTML5 `@:bitmap` constructor accepts the cold decode callback used by
   `FlxTilemap.hx` and reuses the decoded image synchronously on later calls.
   The Flight web pitch probe passed
   the live rate assertions. The stock web probe reported 2 on both
   channels after setting independent rates of 0.5 and 2.
2. **HaxeFlixel Linux acceptance.** FlxInvaders and Mode compile on SDL and
   Winit with both HashLink and hxcpp after the SharedObject Preferences
   migration, the FlxSave path helpers, the text-input rectangle, and the Lime
   hxcpp build fix. The native asset library decodes asynchronously read image
   bytes. The desktop manifest points at copied files for assets that would
   otherwise name embedded classes. All eight unmodified Flight builds pass the
   X11 startup gate. The shader atlas and native project-font registration
   fixes restore the post-splash artwork on SDL and Winit with HashLink and
   hxcpp. FlxInvaders shows its welcome line, aliens, shields and ship. Mode
   shows its title, credit and three labeled buttons. Capture Mode before its
   timed attract replay. Genuine Lime 8.3.2 shows the same scene elements and
   passes the startup gate for both demos on both runtimes. The monochrome
   bitmap text fix matches all 10,880 pixels of the genuine Lime FlxInvaders
   welcome crop on both Flight hosts and runtimes. The crop contains 1,872
   white pixels and zero partial pixels. Local Winit runs use X11 and Mesa
   llvmpipe.

The genuine Linux C++ and HashLink references both pass the X11 artwork
check. The [Linux rerun notes](lime-inventory.md#linux-hxcpp-reference-rerun)
record why the earlier C++ check missed the window.

## builder (68 items)

The Flight 156f4dca re-pin makes TriangleBatch and QuadBatch available as
delegation targets for `Graphics.drawTriangles` and `Graphics.drawQuads`.
TriangleBatch covers GL, WGPU, Canvas, hit testing, and custom shader
streams. QuadBatch expands quads to that triangle stream. Flight’s opt-in
triangle read path and scale9 remap registration overlap the carried
shape-triangle patches. After the re-pin, register the upstream command
path before dropping the carried reads and check atlas pixels, skipped
indices, and nine-slice copies against the existing probes.

### 1. Starling and AS3 acceptance follow-up

Prioritize Stage3D render targets, resource lifetime, render-state changes, texture and upload edges, and BitmapData capture.

- `Tile`, `TileContainer`, `Tileset`, and `Tilemap` · `checklist-display.md` · [342](checklist-display.md?plain=1#L342)
- `BitmapData` · `checklist-display.md` · [411](checklist-display.md?plain=1#L411)
- `SimpleButton` · `checklist-display.md` · [472](checklist-display.md?plain=1#L472)
- `Stage3D` · `spec-display3d.md` · [33](spec-display3d.md?plain=1#L33)
- `Context3D` · `spec-display3d.md` · [56](spec-display3d.md?plain=1#L56), [101](spec-display3d.md?plain=1#L101), [108](spec-display3d.md?plain=1#L108), [110](spec-display3d.md?plain=1#L110), [112](spec-display3d.md?plain=1#L112), [113](spec-display3d.md?plain=1#L113), [130](spec-display3d.md?plain=1#L130), [132](spec-display3d.md?plain=1#L132), [134](spec-display3d.md?plain=1#L134)
- Programs and buffers · `spec-display3d.md` · [151](spec-display3d.md?plain=1#L151), [155](spec-display3d.md?plain=1#L155), [160](spec-display3d.md?plain=1#L160), [170](spec-display3d.md?plain=1#L170), [172](spec-display3d.md?plain=1#L172)
- Textures · `spec-display3d.md` · [179](spec-display3d.md?plain=1#L179), [184](spec-display3d.md?plain=1#L184), [186](spec-display3d.md?plain=1#L186), [188](spec-display3d.md?plain=1#L188), [190](spec-display3d.md?plain=1#L190)
- Context3D value types · `spec-display3d.md` · [240](spec-display3d.md?plain=1#L240)

### 2. Broader parity

- `Graphics` · `checklist-display.md` · [243](checklist-display.md?plain=1#L243), [247](checklist-display.md?plain=1#L247), [250](checklist-display.md?plain=1#L250), [254](checklist-display.md?plain=1#L254), [257](checklist-display.md?plain=1#L257), [264](checklist-display.md?plain=1#L264), [268](checklist-display.md?plain=1#L268), [272](checklist-display.md?plain=1#L272), [284](checklist-display.md?plain=1#L284), [288](checklist-display.md?plain=1#L288), [299](checklist-display.md?plain=1#L299), [304](checklist-display.md?plain=1#L304), [309](checklist-display.md?plain=1#L309), [312](checklist-display.md?plain=1#L312), [316](checklist-display.md?plain=1#L316)
- `BitmapData` · `checklist-display.md` · [365](checklist-display.md?plain=1#L365), [382](checklist-display.md?plain=1#L382), [390](checklist-display.md?plain=1#L390), [393](checklist-display.md?plain=1#L393), [399](checklist-display.md?plain=1#L399), [403](checklist-display.md?plain=1#L403), [416](checklist-display.md?plain=1#L416), [424](checklist-display.md?plain=1#L424), [431](checklist-display.md?plain=1#L431)
- `SimpleButton` · `checklist-display.md` · [460](checklist-display.md?plain=1#L460)
- Renderer-owned side effects noted, not adopted · `checklist-display.md` · [493](checklist-display.md?plain=1#L493), [497](checklist-display.md?plain=1#L497), [504](checklist-display.md?plain=1#L504)
- Highest-value fixture gaps · `checklist-display.md` · [510](checklist-display.md?plain=1#L510), [515](checklist-display.md?plain=1#L515), [518](checklist-display.md?plain=1#L518)
- Display and geometry interactions · `checklist-text-and-xpkg.md` · [227](checklist-text-and-xpkg.md?plain=1#L227), [234](checklist-text-and-xpkg.md?plain=1#L234), [236](checklist-text-and-xpkg.md?plain=1#L236), [240](checklist-text-and-xpkg.md?plain=1#L240)
- BitmapData.draw and Bitmap display interaction · `checklist-text-and-xpkg.md` · [276](checklist-text-and-xpkg.md?plain=1#L276), [284](checklist-text-and-xpkg.md?plain=1#L284), [287](checklist-text-and-xpkg.md?plain=1#L287), [291](checklist-text-and-xpkg.md?plain=1#L291), [293](checklist-text-and-xpkg.md?plain=1#L293), [296](checklist-text-and-xpkg.md?plain=1#L296)
- Highest-value follow-up coverage · `checklist-text-and-xpkg.md` · [319](checklist-text-and-xpkg.md?plain=1#L319), [322](checklist-text-and-xpkg.md?plain=1#L322)

## builder2

### 1. Starling and AS3 acceptance follow-up

Prioritize touch delivery from real mouse input, hit targets, focus and keyboard cancellation, and event ordering used by the acceptance probe.

- **Starling Stage and path diagnostics cleared.** The pinned compile accepts
  the zoom event, Stage color and numeric path coordinates. Chromium verifies
  the zoom event and the Royale vector conversion. See the
  [Stage and path compatibility notes](flight-gaps.md#starling-stage-and-path-compatibility).
- `PublicStageTouchProbe` checks real pointer targeting, capture and bubbling,
  and keyboard cancellation on Chromium, SDL, and Winit.
  [Stage input checklist](checklist-events.md#native-stage-router-difference)

### 2. Broader parity

- [Native render context loss](flight-gaps.md#native-render-context-loss). SDL has
  an in-place context replacement overlay. Winit reports WGPU device loss. Winit
  recovery needs a replacement device, updated surface configuration, and a
  Stage3D command backend.
- The display and render checks cover transform dirtiness, nested color and
  blend state, filter caching, focus removal, and frame broadcasts. The public
  Stage probes run on Chromium, SDL GLX/EGL and Winit. The appearance
  comparison uses the same Flash SWF under pinned Ruffle and the guarded
  OpenFL 9.5.2 comparison. The Adobe projector capture is still pending.
  [Display checklist](checklist-display.md)
  [Event checklist](checklist-events.md)
  [Flash appearance reference](flight-gaps.md#flash-appearance-reference)
- On Xvfb with the repinned SDK, the Winit HashLink public Stage probe
  failed 7 of 20 runs after the displacement expectations were aligned.
  It passed 20 of 20 after the driver waited for Stage pointer and button
  events, then a renderer callback and the updated window pixels. SDL
  GLX and EGL also passed with the synchronized driver.
- The guarded desktop checks cover `NativeApplication` activation and exit
  ordering, the four auto-exit outcomes, `NativeWindow` size limits and
  ownership, and concurrent window input and rendering. The repinned desktop
  SDL and Winit runs passed these probes. [Desktop specification](spec-desktop.md)
- The native `geom/transform` scenario matches the guarded 9.5.2 capture on
  HashLink and hxcpp. Both backends pass perspective centering against a live
  Stage. `NativeStageTelemetryProbe` passes on SDL and Winit with frame markers,
  render timing, and application metadata.
  [Transform specification](spec-geom.md#openflgeomtransform)
  [Telemetry specification](spec-remaining.md#openflprofilertelemetry)
- The SDK with native context-loss handling passed all 126 catalog scenarios
  on HashLink and hxcpp with SDL and Winit. The same SDK passed the six native
  containment, Stage, and window lifecycle probes on SDL GLX, SDL EGL, and Winit
  with both runtimes. Chromium passed the public Stage, public RenderEvent,
  and Stage3D presentation probes.
- The public TextField query and link probes are tracked in the text checklist.
  The remaining native catalog text layout and font discrepancies are owned
  by builder3. [Text checklist](checklist-text-and-xpkg.md#highest-value-follow-up-coverage)

## builder3 (26 items)

### 1. Starling and AS3 acceptance follow-up

Prioritize font selection, text measurement and layout, plus asset and HTTP behavior that can affect startup.

- **Starling follow-up.** The candidate supplies `ImageDecodingPolicy`,
  `LoaderContext.imageDecodingPolicy`, `Camera`, `VideoTexture.attachCamera`, and
  `System.pauseForGCIfCollectionImminent`. The paired run confirms these
  definitions resolve on Flight. The original demo passed the 24-scene
  input exercise. A targeted replay of its compiled Starling classes
  verified eager bitmap decode, streamed texture readiness and detachment,
  and unavailable camera discovery.

### 2. Broader parity

In order of priority after the Starling and HaxeFlixel gates:

1. `NetConnection.call` over HTTP sends an `application/x-amf` POST using the
   existing AMF0 and AMF3 `ByteArray` codecs. The local server checks both
   encodings and the `Responder` result and status callbacks on HashLink,
   hxcpp and Chromium.
2. `LocalConnection.connect` and `send` use `BroadcastChannel` and Web Locks
   in the browser and per-user Unix sockets on Linux. Native peers verify
   exclusive name ownership, ordered AMF arguments, sender status, and reuse
   after close. Chromium verifies iframe delivery, ownership contention, AMF
   arguments and sender status. The macOS and Windows transports remain open.
3. Native plain RTMP supports named streams, `NetStream.send`, ScreenVideo,
   and linear PCM. H.264, AAC, native camera and microphone publication,
   and secure or tunneled transport remain open.
   [NetStream compatibility notes](flight-gaps.md#flash-remoting-and-streaming-transports)

- `Sound` · `spec-media.md` · [63](spec-media.md?plain=1#L63)
- `Video` · `spec-media.md` · [175](spec-media.md?plain=1#L175)
- `Accelerometer` · `spec-remaining.md` · [44](spec-remaining.md?plain=1#L44)
- `openfl.filesystem` · `spec-remaining.md` · [138](spec-remaining.md?plain=1#L138)
- Streaming music · `spec-utils.md` · [219](spec-utils.md?plain=1#L219)
- Display filters and cacheAsBitmap · `checklist-text-and-xpkg.md` · [263](checklist-text-and-xpkg.md?plain=1#L263)
- `BevelFilter` · `spec-filters.md` · [46](spec-filters.md?plain=1#L46), [47](spec-filters.md?plain=1#L47)
- `BlurFilter` · `spec-filters.md` · [54](spec-filters.md?plain=1#L54)
- `ConvolutionFilter` · `spec-filters.md` · [98](spec-filters.md?plain=1#L98), [100](spec-filters.md?plain=1#L100)
- `DisplacementMapFilter` · `spec-filters.md` · [112](spec-filters.md?plain=1#L112), [115](spec-filters.md?plain=1#L115)
- `DropShadowFilter` · `spec-filters.md` · [121](spec-filters.md?plain=1#L121), [127](spec-filters.md?plain=1#L127), [128](spec-filters.md?plain=1#L128), [132](spec-filters.md?plain=1#L132)
- `GlowFilter` · `spec-filters.md` · [145](spec-filters.md?plain=1#L145), [146](spec-filters.md?plain=1#L146), [150](spec-filters.md?plain=1#L150)
- `ShaderFilter` · `spec-filters.md` · [169](spec-filters.md?plain=1#L169), [176](spec-filters.md?plain=1#L176)


## Follow-up after the Flight re-pin

Flight-hx 29aeb098 adds native surfaces that can replace parts of OpenFL's
local desktop bindings. The generated desktop SDK confirms the SDL GL frame
seam is present through `flight.HostSdl` with shared `GlRenderState` and
`GlRenderPass` types. OpenFL's native Stage3D state bridge still needs a
separate parity check. Each integration below needs runtime parity before
its existing provider can retire.

| Owner | Candidate | Verify before removing local code |
| --- | --- | --- |
| builder2 | Gamepad ingress and connect, axis, and button signals | The SDL service on Flight `156f4dca` owns the device handles and event watch. The service overlay exposes ordered raw and mapped observations to `native/desktop-gamepad`, which retains Lime's SDL GUIDs, hat values, held controls, and live mapping changes. |
| builder3 | Shell process spawning with a working directory | Flight `156f4dca` exposes child pipes, termination and a blocking wait. Flight-hx `5211e828` desktop still needs the shell feature, and the C spawn entry point needs to distinguish an OS launch failure from a started child so `NativeProcess.start` can throw error 3219. Verify the replacement with `NativeProcessSmoke`. |
| builder3 and builder2 | Channel, stream, and bus pan | Per-channel and mixer pan changes reached the repinned SDL audio device on both window hosts. The HashLink and hxcpp PCM captures matched. Keep the local OpenAL filters and auxiliary sends until the upstream mixer provides equivalent behavior. |
| builder2 and builder3 | Clipboard watch, file dialog handles, and locale | The clipboard watch now subscribes to Flight's SDL service. Keep the native clipboard text bridge for synchronous reads. The configured dialog bridge still supplies titles and starting paths. Locale keeps its host-independent lookup and Lime's raw Linux locale string. |
| builder2 | Native WGPU device loss and app-window render-context loss | Winit device and surface replacement remains open. Keep the native Stage3D GL state binding for the scoped render pass. |
| builder3 and builder | Native video hosts | Compare playback and texture ownership on GL and WGPU. |
| builder2 | Winit compressed texture upload | BC1 ATF 2D passes with the compressed-image resolver and uploader registered. The direct WGPU uploader samples all six cube faces. The compressed-image resolver accepts only single-face images. |

The previous Linux64 SDK with SDL 3.4.22 passed the local mapped gamepad and
raw joystick probes on SDL and Winit with HashLink and hxcpp. The packaged bridge
fixture also checks GUIDs, remapping, and both rumble motors. A direct
`flight_attach_gamepad_input` probe on both window hosts receives mapped
connect, stick, button, and disconnect callbacks, with extra stick events
during a same-turn press and release. The same probe receives no callbacks for
an unmapped SDL virtual joystick. The compatibility adapter consumes the
service's raw observations for unmapped joysticks and uses the same SDL handles
for device metadata and remapping.

The SDL and Winit two-process clipboard probe receives an external replacement
through the service notification before reading it. The current native locale
guard preserves OpenFL `fr-FR` and the Lime `fr_FR.UTF-8` string when `LC_ALL`
and `LANG` select different locales. Flight's Winit locale capability can
return `de-DE` in that environment. The app-window capability also needs a
live window, while OpenFL's public locale queries work before one opens.

The Linux64 SDK passed the OpenFL SDL Stage3D and Lime GL probes on GLX
and EGL. The SDK's scoped GL callback restored the viewport and scissor
state. It rejected context reselection inside the callback, which
OpenFL's native Stage3D composite currently calls.

The Linux Winit device advertises `TEXTURE_COMPRESSION_BC`. The original
and rebuilt SDKs both render the same 4 × 4 BC1 ATF through a Flight sprite
when the compressed-image resolver and upload function are registered.
Disabling upload leaves the background visible. The direct WGPU container
uploader samples all six cube faces, with the same RGBA values as the
public SDL Stage3D uploads. Flight's
`wgpu_compressed_texture.rs::upload_wgpu_compressed_image` limits the
compressed-image resolver to single-face, single-layer sources. The
Winit Stage3D command and composition interface remains open.

The forced-loss probe destroys Winit's real WGPU device and verifies that the
window reports loss, retires the frame renderer, and keeps delivering updates.
The pinned host exposes the current device and surface creation, and the
replacement-device and surface-reconfiguration API remains open.

## Same-target compatibility triage

Use the interp fixtures as the common baseline and list exact per-target fields
when a guarded OpenFL 9.5.2 and Lime 8.3.2 build reproduces Flight's value.
The harness accepts only the listed target, scenario, path, and value.
It still compares the rest of that scenario.

| Scenario or probe | Tag | Evidence and next action |
| --- | --- | --- |
| `integration/display-geom` shape hit between two fills | target-difference | Guarded Chromium and Flight both include the gap in the bounds and exclude it from the filled shape. The interpreter fixture includes it in both tests. The browser observation covers only the precise hit at that point. |
| `external/external-interface` availability | target-difference | Chromium HTML5 reports `true` on both implementations. |
| `system/capabilities` printing and `printing/print-job` support | target-difference | Chromium HTML5 reports both capability flags as `true`; PrintJob starts successfully on both. |
| `system/capabilities` browser platform | verified | Guarded Chromium reports `HTML5` for the OS and `OpenFL HTML5` for the manufacturer, matching Flight. The exact browser observations also cover `StandAlone` and the false 32-bit-process flag. Flight reports its documented `WEB 32,0,0,0` compatibility version. |
| `ui/defaults` and `ui/multitouch` touch capability | target-difference | Chromium HTML5 without touch emulation reports `false` on both implementations. |
| `globalization/date-time-formatter` locale IDs | target-difference | Guarded Chromium HTML5 and Flight return an empty list and the same patterns and formatted values. |
| `globalization/locale-id` language for `en_US` | target-difference | The guarded HTML5 getter yields no language or region for non-default locales, matching Flight. The observations list the exact fields. |
| `ui/keyboard` caps-lock primitive | target-difference | Guarded HashLink and C++ expose a Bool, matching Flight. |
| `system/capabilities` total-memory runtime type | target-difference | Guarded C++ and Flight both report TFloat. |
| `utils/byte-array` zero-initialization | target-difference | The same ten-byte allocation reads as all zero in guarded Chromium, HashLink, and C++, matching Flight. |
| `events/event-basics` non-cancelable default prevention | verified | Guarded OpenFL and Flight HashLink return the same prevention state. The fixture compares the value before and after the call, and the raw fields capture the target's default. |
| `events/clone-inventory` and `events/public-surface` HashLink execution | verified | Guarded OpenFL 9.5.2 and Flight reproduce the same null-class and reflective-constructor exceptions. Both catalogs use typed constructors and guard class lookups for anonymous field values. The HashLink exit-event string has the same uppercase `NaN` in both runs. |
| `ui/keyboard` num-lock primitive | target-difference | Guarded OpenFL 9.5.2 and Flight both expose a `Bool` on HashLink and C++. The interp fixture records a null value and a false runtime type check. |
| `desktop/native-window` activation and requested bounds | verified | Stock and Flight remain inactive immediately after requesting focus on HashLink and C++. Stock also exposes integer requested bounds and size limits before the event loop runs. Flight now exposes those values while continuing to dispatch geometry events from observed host changes. |
| `display/bitmap-data` drawShape and `display/rendering-composition` bitmap draws | target-difference | Guarded OpenFL 9.5.2 and Lime 8.3.2 HashLink Cairo, C++ Cairo, and Chromium HTML5 capture six colored pixels in the direct draw and twelve in the cached draw. The native references also capture six colored pixels in `drawShape`. |
| `display/rendering-composition` Chromium cached draw | verified | The WebGL bitmap cache clears to `opaqueBackground` and uses OpenFL's padded dimensions. The pinned Chromium harness matches both 30-pixel arrays. Guarded HTML5 probes also match background changes, nested caches, bitmap-only draws, and a color-matrix filter. |
| `display/loader` and `display/loader-info` bitmap content | verified | A guarded HashLink and C++ probe loads a valid red PNG and completes with an empty Bitmap for a corrupt PNG. Flight desktop matches the pixels, dimensions, byte counters, and completion event. The graphics and loader scenarios pass on HashLink and C++. |
| `display/advanced` Perlin noise | target-difference | Guarded stock and Flight HashLink produce the same twelve pixels. The interpreter produces a different repeatable sequence. |
| `text/surface` layout-edge line counts | target-difference | Guarded Chromium, Linux HashLink, and Linux hxcpp report four lines before and after disabling multiline, matching Flight. The interpreter reports three. The native input path also verifies cancellation, bubbling, and link activation. The guarded HashLink probe registers the same DejaVu Serif face from bytes because the local stock `Font.fromFile` binding faults. |
| `text/unmapped` native scroll and dimensions | verified | Guarded Linux HashLink and hxcpp agree with Flight on 44-by-42 px, three lines, and a maximum scroll position of three. The catalog checks those values on both native targets. |
| `net/datagram-socket` and `text/font-and-style` | target-difference | Guarded HashLink and hxcpp both construct UDP sockets and agree on bind, close, and errors. Both return null for an empty `Font.fromBytes`. The fixtures check the exact native results. |
| `net/file-reference` | verified | The synchronous catalog creates a hidden SDL host and discards pending dialog requests before pumping. The live HashLink SDL and Winit smoke exercises browse, upload, download, and selected files using the native services handle. |
| `media/sound-lifecycle` PCM load | verified | The native resource keeps the source sample rate, including the 4 Hz input in the fixture. The same event sequence passes on HashLink and hxcpp. |
| `text/text-field` autoSize and `text/text-field-behavior` format metrics | verified | Native layout and rendering round each glyph advance before applying letter spacing and scale ascent and descent from the selected face. Guarded stock and Flight on HashLink and hxcpp agree on 54-by-18 px for the initial autosize modes, center and right x positions of 63 and 86 px, and a first-character boundary height of 13.96875 px. The formatted line is 190 px with Flash spacing and 192.5 px in the stock native capture. |
| `text/text-field` and `text/text-field-behavior` Chromium | verified | Text widths retain Canvas fractions and programmatic selection retains the requested indices. Stock HTML5 ignores letter spacing in its measurements and draws. Flight follows Flash and adds 25 px between the eleven glyphs in the formatted line, giving a width of 190.267578125 px. |
| `events/advanced` mouse localX and `display/stage-layout` fullscreen crop | verified | Native synthetic windows now supply their intended dimensions and fullscreen state. HashLink and C++ match the captured localX of 5 and crop scale of 6. |
| `ui/game-input` native probe | verified | The scenario uses the shared gamepad signal on HashLink and C++. SDL and Winit device delivery is covered by the desktop smoke probes. |
| `filters/properties` and `geom/transform` desktop probes | verified | Native filter assertions use the descriptors consumed by the desktop renderer. The transform checks draw nested bitmaps and a color-matrix filter into BitmapData and compare the resulting pixels with guarded stock captures. Projection defaults are checked relative to the current Stage midpoint. |

The full pinned desktop rerun at `454ffcd` recorded 107 passed, 12 failed,
and 7 blocked on HashLink and 109 passed, 10 failed, and 7 blocked on hxcpp.
Both runtimes passed 31 display and Stage3D scenarios. The Screen scenario
remains blocked on the desktop Screen adapter. The filter and Transform
probes were added after that run.
The latest packaged run passes Screen and Transform and records 116 passed,
6 failed, and 4 blocked on both runtimes. The native filter descriptor
inspection still needs a probe for the active renderer.

Legacy Flight 0.4 HashLink is non-gating. An empty program with `-lib flight`
compiles, as does importing only `flight.types.Vector2Like`. Importing
`flight.Geometry` or `flight._Geometry` reproduces the compiler failure
without running a scenario or loading OpenFL's macros. The facade import
passes typing with `--no-output`, but fails during HashLink code generation
even with full DCE. The equivalent OpenFL point compiles on JavaScript, and
the pinned Flight 0.6 HashLink catalog builds and runs. These observations
localize the issue to legacy Flight geometry code generation without
identifying a specific recursive type.
