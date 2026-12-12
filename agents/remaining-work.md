# Remaining compatibility work

The full paired AS3 gate scored 24/24 for Flight and 17/24 for OpenFL
9.5.2 with Starling 2.8 scored on main-menu construction after asset loading.
Unmodified AS3 Flixel Mode also passed through Chromium state creation.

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
| builder | 1753 | 3594 |
| builder2 | 0 | 801 |
| builder3 | 212 | 1259 |
| integration | 388 | 388 |

The 388 integration matches are vendored tool signatures. Runtime tooling checks
separately cover whether the CLI can compile and run a project.

The current builder audit also matches 1,850 of 1,986 JavaScript declarations.
All 281 declarations in `lime.math` and the Image, ImageBuffer, ImageChannel,
ImageFileFormat, ImageType and PixelFormat group match on HashLink, hxcpp and
JavaScript. The pinned Lime and Flight HashLink math and image probes pass.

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
2. **integration, SDK packaging.** The unmodified FlxInvaders and Mode
   builds stop on both HashLink and hxcpp with the pinned desktop SDK.
   The first SDL and Winit error is `openfl/net/SharedObject.hx:8` reporting
   `Type not found : flight.Storage`. Builder3 owns the net adapter blocker.
   The genuine Lime 8.3.2 reference binaries reran successfully in the
   X11 artwork gate for both demos and both runtimes.

The genuine Linux C++ and HashLink references both pass the X11 artwork
check. The [Linux rerun notes](lime-inventory.md#linux-hxcpp-reference-rerun)
record why the earlier C++ check missed the window.

## builder (68 items)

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

- Native Stage3D device loss · `spec-display3d.md` · [39](spec-display3d.md?plain=1#L39).
  Detect SDL GL context resets through `GL_ARB_robustness` or `GL_KHR_robustness`
  and WGPU device loss on Winit. Follow the browser sequence for Stage3D disposal,
  recreation, and `Event.CONTEXT3D_CREATE`. A forced-loss smoke on each host
  verifies resource invalidation and event order.
  The pinned SDL host on Mesa reports both robustness extensions, a zero
  context flag mask, and `GL_NO_RESET_NOTIFICATION` on GLX and EGL. The host
  needs to request reset notification and replace the context behind its
  existing window. Destroying a live Winit window's WGPU device resolves
  its loss promise with `Destroyed`. After pumping, the host still returns
  the same device. Winit needs a replacement device and surface
  configuration, followed by a Stage3D command backend using that device.
- `Graphics` · `checklist-display.md` · [243](checklist-display.md?plain=1#L243), [247](checklist-display.md?plain=1#L247), [250](checklist-display.md?plain=1#L250), [254](checklist-display.md?plain=1#L254), [257](checklist-display.md?plain=1#L257), [264](checklist-display.md?plain=1#L264), [268](checklist-display.md?plain=1#L268), [272](checklist-display.md?plain=1#L272), [284](checklist-display.md?plain=1#L284), [288](checklist-display.md?plain=1#L288), [299](checklist-display.md?plain=1#L299), [304](checklist-display.md?plain=1#L304), [309](checklist-display.md?plain=1#L309), [312](checklist-display.md?plain=1#L312), [316](checklist-display.md?plain=1#L316)
- `BitmapData` · `checklist-display.md` · [365](checklist-display.md?plain=1#L365), [382](checklist-display.md?plain=1#L382), [390](checklist-display.md?plain=1#L390), [393](checklist-display.md?plain=1#L393), [399](checklist-display.md?plain=1#L399), [403](checklist-display.md?plain=1#L403), [416](checklist-display.md?plain=1#L416), [424](checklist-display.md?plain=1#L424), [431](checklist-display.md?plain=1#L431)
- `SimpleButton` · `checklist-display.md` · [460](checklist-display.md?plain=1#L460)
- Renderer-owned side effects noted, not adopted · `checklist-display.md` · [493](checklist-display.md?plain=1#L493), [497](checklist-display.md?plain=1#L497), [504](checklist-display.md?plain=1#L504)
- Highest-value fixture gaps · `checklist-display.md` · [510](checklist-display.md?plain=1#L510), [515](checklist-display.md?plain=1#L515), [518](checklist-display.md?plain=1#L518)
- Display and geometry interactions · `checklist-text-and-xpkg.md` · [227](checklist-text-and-xpkg.md?plain=1#L227), [234](checklist-text-and-xpkg.md?plain=1#L234), [236](checklist-text-and-xpkg.md?plain=1#L236), [240](checklist-text-and-xpkg.md?plain=1#L240)
- BitmapData.draw and Bitmap display interaction · `checklist-text-and-xpkg.md` · [276](checklist-text-and-xpkg.md?plain=1#L276), [284](checklist-text-and-xpkg.md?plain=1#L284), [287](checklist-text-and-xpkg.md?plain=1#L287), [291](checklist-text-and-xpkg.md?plain=1#L291), [293](checklist-text-and-xpkg.md?plain=1#L293), [296](checklist-text-and-xpkg.md?plain=1#L296)
- Highest-value follow-up coverage · `checklist-text-and-xpkg.md` · [319](checklist-text-and-xpkg.md?plain=1#L319), [322](checklist-text-and-xpkg.md?plain=1#L322)

## builder2 (14 items)

### 1. Starling and AS3 acceptance follow-up

Prioritize touch delivery from real mouse input, hit targets, focus and keyboard cancellation, and event ordering used by the acceptance probe.

- **Starling Stage and path diagnostics cleared.** The pinned compile accepts
  the zoom event, Stage color and numeric path coordinates. Chromium verifies
  the zoom event and the Royale vector conversion. See the
  [Stage and path compatibility notes](flight-gaps.md#starling-stage-and-path-compatibility).
- `DisplayObject` · `checklist-display.md` · [86](checklist-display.md?plain=1#L86)

### 2. Broader parity

- `DisplayObject` · `checklist-display.md` · [53](checklist-display.md?plain=1#L53)
- `DisplayObjectContainer` · `checklist-display.md` · [130](checklist-display.md?plain=1#L130)
- `Stage` · `checklist-display.md` · [199](checklist-display.md?plain=1#L199), [228](checklist-display.md?plain=1#L228)
- 5. Frame and render broadcasts · `checklist-events.md` · [281](checklist-events.md?plain=1#L281)
- Highest-value follow-up coverage · `checklist-text-and-xpkg.md` · [316](checklist-text-and-xpkg.md?plain=1#L316)
- `NativeApplication` · `spec-desktop.md` · [73](spec-desktop.md?plain=1#L73), [77](spec-desktop.md?plain=1#L77)
- `NativeWindow` · `spec-desktop.md` · [104](spec-desktop.md?plain=1#L104), [146](spec-desktop.md?plain=1#L146)
- `Transform` · `spec-geom.md` · [137](spec-geom.md?plain=1#L137)
- `openfl.profiler.Telemetry` · `spec-remaining.md` · [349](spec-remaining.md?plain=1#L349)

## builder3 (26 items)

### 1. Starling and AS3 acceptance follow-up

Prioritize font selection, text measurement and layout, plus asset and HTTP behavior that can affect startup.

- **Starling follow-up.** The candidate supplies `ImageDecodingPolicy`,
  `LoaderContext.imageDecodingPolicy`, `Camera`, `VideoTexture.attachCamera`, and
  `System.pauseForGCIfCollectionImminent`. The paired run confirms these
  definitions resolve on Flight. Verify behavior from the unmodified demo
  once the generated MeshBatch initializer is corrected. The compiler now
  accepts the Ubuntu font and non-font embeds.

### 2. Broader parity

In order of priority after the Starling and HaxeFlixel gates:

1. `NetConnection.call` over HTTP. Use an `application/x-amf` POST with the
   existing AMF0 and AMF3 `ByteArray` codecs and HTTP transports on browser
   and desktop. Verify the request envelope and `Responder` result and status
   callbacks against a local server.
2. `LocalConnection.connect` and `send`. Use `BroadcastChannel` in the browser
   and local IPC on desktop. Preserve connection name ownership, argument
   order, and send status across two peers.
3. `NetStream.send` and RTMP streaming. Record the browser transport limits
   before adding support on runtimes that can reach an RTMP server.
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
| builder2 | Gamepad ingress and connect, axis, and button signals | Keep `native/desktop-gamepad` for raw joystick events, GUIDs, SDL mapping changes, and controller rumble. The re-pinned ingress has partial mapped-controller coverage. |
| builder3 | Shell process spawning with a working directory | Flight-hx 29aeb098 exposes `spawnShellProcess` and the `cwd` option. Migration requires a native `HostShellProcessCapability` and child pipe, exit, and termination bindings. Run `NativeProcessSmoke` against that provider before retiring `shared/native/process`. |
| builder3 and builder2 | Channel, stream, and bus pan | Verify `SoundChannel.pan` on both hosts. Keep the local OpenAL filters and auxiliary sends until the upstream mixer provides equivalent behavior. |
| builder2 and builder3 | Clipboard watch, file dialog handles, and locale | Check notification teardown, file paths and cancellation, and locale formatting before removing `native/desktop-dialog`, `native/desktop-locale`, or the clipboard bridge. |
| builder | Native WGPU device loss and app-window render-context loss | Verify Stage3D recovery and event ordering. Keep the native Stage3D GL state binding for the scoped render pass. |
| builder3 and builder | Native video hosts and compressed texture upload | Compare playback, texture ownership, and compressed upload behavior on GL and WGPU. |

The final Linux64 SDK with SDL 3.4.22 passes the local mapped gamepad and raw
joystick probes on SDL and Winit with HashLink and hxcpp. The packaged bridge
fixture also checks GUIDs, remapping, and both rumble motors. A direct
`flight_attach_gamepad_input` probe on both window hosts receives mapped
connect, stick, button, and disconnect callbacks, with extra stick events
during a same-turn press and release. The same probe receives no callbacks for
an unmapped SDL virtual joystick. The generated Flight API has no controller
GUID, SDL remapping, or dual-motor rumble entry points.

The Linux64 SDK passed the OpenFL SDL Stage3D and Lime GL probes on GLX
and EGL. The SDK's scoped GL callback restored the viewport and scissor
state. It rejected context reselection inside the callback, which
OpenFL's native Stage3D composite currently calls.

The SDK parsed and uploaded a BC1 ATF block on SDL GL. Its upload helper
used a temporary texture and cleared the caller's previous 2D texture
binding. OpenFL's existing upload rendered the 2D texture and six
distinct cube faces on both drivers. On the Linux Winit test device, the
registered compressed-image resolver could not resolve the same BC1
resource after enabling upload.

Winit exposed the device-loss signal on a live render state. Closing
the window left the retained device live. A forced device loss and
replacement-device path remain needed to verify recovery and event order.

## Same-target compatibility triage

Use the interp fixtures as the common baseline and list exact per-target fields
when a guarded OpenFL 9.5.2 and Lime 8.3.2 build reproduces Flight's value.
The harness accepts only the listed target, scenario, path, and value.
It still compares the rest of that scenario.

| Scenario or probe | Tag | Evidence and next action |
| --- | --- | --- |
| `external/external-interface` availability | target-difference | Chromium HTML5 reports `true` on both implementations. |
| `system/capabilities` printing and `printing/print-job` support | target-difference | Chromium HTML5 reports both capability flags as `true`; PrintJob starts successfully on both. |
| `ui/defaults` and `ui/multitouch` touch capability | target-difference | Chromium HTML5 without touch emulation reports `false` on both implementations. |
| `globalization/date-time-formatter` locale IDs | target-difference | Guarded Chromium HTML5 and Flight return an empty list and the same patterns and formatted values. |
| `globalization/locale-id` language for `en_US` | target-difference | The guarded HTML5 getter yields no language or region for non-default locales, matching Flight. The observations list the exact fields. |
| `ui/keyboard` caps-lock primitive | target-difference | Guarded HashLink and C++ expose a Bool, matching Flight. |
| `system/capabilities` total-memory runtime type | target-difference | Guarded C++ and Flight both report TFloat. |
| `utils/byte-array` zero-initialization | target-difference | The same ten-byte allocation reads as all zero in guarded Chromium, HashLink, and C++, matching Flight. |
| `events/event-basics` non-cancelable default prevention | verified | Guarded OpenFL and Flight HashLink return the same prevention state. The fixture compares the value before and after the call, and the raw fields capture the target's default. |
| `events/clone-inventory` and `events/public-surface` HashLink execution | verified | Guarded OpenFL 9.5.2 and Flight reproduce the same null-class and reflective-constructor exceptions. Both catalogs use typed constructors and guard class lookups for anonymous field values. The HashLink exit-event string has the same uppercase `NaN` in both runs. |
| `ui/keyboard` num-lock primitive on HashLink | target-difference | Guarded OpenFL 9.5.2 and Flight both expose a `Bool`. The interp fixture records a null value and a false runtime type check. |
| `display/bitmap-data` drawShape and `display/rendering-composition` bitmap draws | target-difference | Guarded OpenFL 9.5.2 and Lime 8.3.2 HashLink Cairo, C++ Cairo, and Chromium HTML5 capture six colored pixels in the direct draw and twelve in the cached draw. The native references also capture six colored pixels in `drawShape`. |
| `display/rendering-composition` Chromium cached draw | verified | The WebGL bitmap cache clears to `opaqueBackground` and uses OpenFL's padded dimensions. The pinned Chromium harness matches both 30-pixel arrays. Guarded HTML5 probes also match background changes, nested caches, bitmap-only draws, and a color-matrix filter. |
| `display/loader` and `display/loader-info` bitmap content | verified | A guarded HashLink and C++ probe loads a valid red PNG and completes with an empty Bitmap for a corrupt PNG. Flight desktop matches the pixels, dimensions, byte counters, and completion event. The graphics and loader scenarios pass on HashLink and C++. |
| `display/advanced` Perlin noise | target-difference | Guarded stock and Flight HashLink produce the same twelve pixels. The interpreter produces a different repeatable sequence. |
| `text/surface` layout-edge line counts | target-difference | The guarded Chromium HTML5 reference and Flight report four lines and identical line text for the mixed tab, CRLF, and Unicode sample. Both still report four with multiline disabled. Interp reports three in both modes. |
| `text/text-field` autoSize and `text/text-field-behavior` format metrics | defect | After the font-selection and letter-spacing fixes, Flight HashLink and C++ measure 55 px for center autosize and 191 px for the formatted line. Stock native OpenFL with working Lime measures 54 px and 192.5 px. The interp fixture’s 4 px and 0 px values come from its fontless baseline. With bundled Noto, Flight base/positive/negative widths are 137/164/126 px and stock reports 137/164.5/126 px. |
| `events/advanced` mouse localX and `display/stage-layout` fullscreen crop | verified | Native synthetic windows now supply their intended dimensions and fullscreen state. HashLink and C++ match the captured localX of 5 and crop scale of 6. |
| `ui/game-input` native probe | verified | The scenario uses the shared gamepad signal on HashLink and C++. SDL and Winit device delivery is covered by the desktop smoke probes. |
| `filters/properties` and `geom/transform` desktop probes | verified | Native filter assertions use the descriptors consumed by the desktop renderer. The transform checks draw nested bitmaps and a color-matrix filter into BitmapData and compare the resulting pixels with guarded stock captures. Projection defaults are checked relative to the current Stage midpoint. |

The full pinned desktop rerun at `454ffcd` recorded 107 passed, 12 failed,
and 7 blocked on HashLink and 109 passed, 10 failed, and 7 blocked on hxcpp.
Both runtimes passed 31 display and Stage3D scenarios. The Screen scenario
remains blocked on the desktop Screen adapter. The filter and Transform
probes were added after that run.

Legacy Flight 0.4 HashLink is non-gating. An empty program with `-lib flight`
compiles, as does importing only `flight.types.Vector2Like`. Importing
`flight.Geometry` or `flight._Geometry` reproduces the compiler failure
without running a scenario or loading OpenFL's macros. The facade import
passes typing with `--no-output`, but fails during HashLink code generation
even with full DCE. The equivalent OpenFL point compiles on JavaScript, and
the pinned Flight 0.6 HashLink catalog builds and runs. These observations
localize the issue to legacy Flight geometry code generation without
identifying a specific recursive type.
