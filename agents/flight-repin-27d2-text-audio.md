# Flight 27d25647 text, audio and compression re-pin

Flight-hx `04588d99` packages Flight `27d25647` as `0.8.0-alpha.1`. Flight-hx contributes only `0022-preserve-path-release.patch`. The former OpenFL slice of 22 entries retains 15 after the changes below.

| Previous patch | Flight 27d25647 disposition | OpenFL behavior and verification |
| --- | --- | --- |
| `native/desktop-text/flight-wrap.patch` | Rebased. Flight still consumes overflowing spaces at automatic wraps. | Keep `retain_wrapped_trailing_space` and the line-end tracking correction for terminal spaces. OpenFL opts in for justified text. Run `ConsumerWrapSmoke`, `NativeDesktopTextLayoutSmoke` and `text/text-field-behavior`. |
| `native/desktop-text/letter-spacing.patch` | `50634bde5` counts tracking once and removes the last glyph's tracking advance. The terminal-space correction moved into `flight-wrap.patch`. | Explicit trailing spaces and spaces retained on an automatic wrap lose their last advance of tracking. Tabs keep tab-stop behavior. Compare formatted spans and positive and negative tracking in the layout probes. |
| `native/desktop-text/render-letter-spacing.patch` | Retired with `90789b69f`, which applies format tracking to native text measurement and painting. | Run the native text frame and recorded pixel checks for tracked, kerned and plain runs. |
| `native/desktop-text/system-font-style.patch` | `1de6fa8f7` selects family variants and synthesizes missing bold and italic styles. Retain the full-name alias comparison. | Native embedded TextFields use the registered face's own style. `PublicDesktopTextProbe` verifies regular widths before a named variant is registered and live relayout after registration. |
| `native/desktop-text/font-vertical-metrics.patch` | Retired with `805b7b049` and `3bdb53067`. Flight layout reads metrics from the shaper. | The adapter still rounds hinted advances and gets empty-line metrics through `flight_get_font_metrics`. Run the line metrics and pixels checks. |
| `native/desktop-text-canvas/flight-canvas.patch` | Rebased after `1de6fa8f7` and `3bdb53067`. Flight owns the text host and native Canvas constructor. | Retain the GL rich-text helpers, access to the selected face's glyph outlines, and the writable Tiny Skia provider for native raster and monochrome text. Run `NativeDesktopTextFrameSmoke` and `NativeFlixelTextSmoke`. |
| `native/desktop-text/short-text-runs.patch` | Rebased on the font selection and synthesis in `1de6fa8f7`. | The bounded per-face shaping cache keys the requested style. Each caller gets its own rounded run. Check font shaping and paired GamepadTest first-connect timing. |
| `native/desktop-text/flight-text-dev-profile.patch` | Retained. Flight's dev profile leaves layout, shaping, font parsing and Tiny Skia unoptimized. | Run paired GamepadTest and the native text frame smoke with the staged dev SDK. |
| `native/desktop-audio-samples/flight-sample-streams.patch` | Rebased on `4ec002356`. Flight exposes low-water callbacks and device suspension. | Retain bounded stereo queuing, frame counts, end-of-input and applied PCM filter, echo and send processing. Run the native Sound and OpenAL signal probes. |
| `native/desktop-audio/flight-device-suspend.patch` | Retired as a separate patch. `4ec002356` supplies the mixer suspension state. The sample-stream patch exposes that state with continuous silent output on SDL. | Decoded playback uses the already-open SDL device and preserves its suspension. `NativeAudioDeviceSuspendProbe` checks both playback cursors and the silent intervals in the PCM capture. |
| `native/desktop-audio-samples/flight-direct-filter.patch` | Folded into the residual sample-stream patch. Flight has no PCM direct-filter setter for this queue. | `LimeOpenALFilterProbe` checks the Rust-owned filter seam and a two-tone response. |
| `native/desktop-audio-samples/flight-aux-echo.patch` | Folded into the residual sample-stream patch. Flight has no auxiliary echo slot processing for this queue. | `LimeOpenALEchoProbe` checks slot retirement, tail frames and tap timing. |
| `native/desktop-audio-samples/flight-filtered-sends.patch` | Folded into the residual sample-stream patch. Flight has no per-stream auxiliary gain and filter setters for this queue. | `LimeOpenALFilteredSendProbe` checks independent wet gain and filtering. |
| `native/desktop-audio/flight-mp3-dev-profile.patch` | Retained. Flight's dev profile leaves both nanomp3 crates unoptimized. | Check MP3 load and playback in the staged native SDK. |
| `native/compression/flight-zlib-stream.patch` | Rebased. `5d98db9c8` specifies exact-member framing for Flight's generic decoder. | Keep checked raw DEFLATE, checked first-member byte count and bounded prefix inspection. Run ByteArray failure/rollback and Lime Bytes zlib checks. |
| `scripts/flight-wrap-web.patch` | Rebased on `50634bde5`, with the same residual as native. | Check justified trailing spaces and line-end tracking. A differential against the previous patch matched all 336 layouts. |
| `scripts/flight-text-group-spacing-web.patch` | Rebased on `90789b69f`. Flight measures and applies native tracking in its renderers. | Keep one group painter for kerning, tabs and positioned drawing when Canvas spacing support is absent. The recording-context fallback probe passed. |
| `scripts/flight-text-canvas-spacing-web.patch` | Rebased on `90789b69f`. Canvas now sets tracking. | Use the common group painter to honor kerning and positioned fallback. Run `PublicTextWebSmoke`. |
| `scripts/flight-text-wgpu-spacing-web.patch` | Rebased on `90789b69f`. WGPU now sets tracking on its raster Canvas. | Use the same group painter for fallback and kerning. Bundle the WGPU text renderer and check tracked runs. |
| `scripts/flight-text-dom-spacing-web.patch` | Rebased on `90789b69f`. Flight now writes CSS letter spacing. | Retain CSS `font-kerning` for authored overrides. Check DOM rich text with kerning enabled and disabled. |
| `scripts/flight-text-sampling-web.patch` | Rebased on `90789b69f`. GL now sets text tracking. | Use the common group painter and retain the per-raster smoothing override. Run `PublicTextWebSmoke` and `StaticTextDisplayProbe`. |
| `scripts/flight-zlib-stream-web.patch` | Rebased. `5d98db9c8` specifies exact-member framing for Flight's generic decoder. | Keep checked raw and first-member decoding plus bounded prefix inspection. Web differential passed 100 member prefixes plus checksum, suffix and limit controls. Run `ZlibFailureProbe` and the npm ByteArray consumer budget. |

### Dev profile checks

On the new pin, shaping 1,600 distinct controller labels with an embedded
Noto Serif face took a median of 2,305 ms with dev optimization disabled for
the text dependencies and 41 ms with the retained settings. The summed
advances matched across five runs per configuration.

The ProjectJumper `ScrollingSpace.mp3` file decoded to 10,891,008 samples
with the same first-sample-per-frame checksum in both dev profiles. Median
decode time across five runs was 14,839 ms with default optimization and
9,590 ms with the retained nanomp3 settings. These measurements cover shaping
and decoding, respectively. App startup and presentation also use code
outside these measurements.

### Staged verification

The strict source check passed all 47 OpenFL patches on the combined
re-pin. The Linux64 desktop SDK staged 17 native producer patch entries
and verified all three native artifact hashes.

HashLink and hxcpp passed 62 packaged probe runs across SDL GLX, SDL EGL and
Winit, including public TextField interaction, native glyph pixels, the
Flixel welcome crop, decoded and queued audio suspension, OpenAL filtering
and echo, and zlib failure and rollback behavior. The native text catalog
passed five scenarios on each route. All runs used the existing fixtures.

Chromium passed the public TextField, wrapping and zlib probes and the
11 browser text catalog cases. The npm ByteArray consumer measured 169,732
bytes minified and 45,474 bytes gzipped, within the 170,000 and 46,000 limits.
The interpreter passed all 125 scenarios.
