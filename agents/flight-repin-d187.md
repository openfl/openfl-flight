# Flight re-pin candidate: d1878d0 (flight-hx 032405e8)

Measured by review on 2026-12-14. This is not adopted yet; the current pin stays Flight 27d25647 via flight-hx 04588d99.

- flight-hx `032405e826e00fed4d0e541b9c6bdd4d354d4b4b`, "pin Flight develop to d1878d0".
- Flight `d1878d01d0026862e5e41efcb1c0e3c0ae865533`, 138 commits after 27d25647 (a descendant).
- The flight-hx manifest still carries only `0022-preserve-path-release.patch`.
- The build hooks in `scripts/build-flight-desktop.mjs` still match: the host-profile feature and define strings, and the `if (hlInclude) {` entry.

## Strict cumulative triage of our 47 patches

30 apply, 17 conflict, and none are fully absorbed (no patch reverse-applies). At 27d25647 all 47 apply.

### Upstreamed: verify, then drop or shrink

| Patch | Upstream commit | Notes |
|---|---|---|
| `native/desktop-graphics/gl-vector-clip.patch` | a9fd063b6, restore clip contour buffer binding | Same fix. Drop. |
| `scripts/flight-render-proxy-kind-web.patch` | b79d70137, restore source kind after adapter disengages | Fixed in Rust and TS. Drop if the render-proxy cases stay green. |
| `scripts/flight-render-pass-cleanup-web.patch` | d3e9920fe, clean up after failed node draws | Drop if the failed-draw cases stay green. |
| `native/compression/flight-zlib-stream.patch` and `scripts/flight-zlib-stream-web.patch` | 38430f584, accept suffix bytes after the zlib trailer | Partial. Rebase what is left: the dynamic Huffman tree checks and the stream member status. |

### Upstream changed the semantics: rebase against fixtures

- `native/desktop-text/flight-wrap.patch` and `scripts/flight-wrap-web.patch`.
  - Upstream cdb2dca77 now hangs every space before a wrap.
  - Our opt-in `retainWrappedTrailingSpace` must be re-checked against the TextField fixtures. It may shrink or be dropped.
- `scripts/flight-text-dom-spacing-web.patch` and `scripts/flight-text-sampling-web.patch`.
  - Upstream cfa541908 adds per-run kerning, and 4c02fd8f8 adds text raster controls.

### Context drift only: mechanical rebase

| Patch | What changed upstream |
|---|---|
| `native/desktop-gamepad/flight-service-event-pump.patch` | 03062f1a3 added documentation lines only. |
| `native/desktop-audio-samples/flight-sample-streams.patch` | Crate renamed from flight-host-audio-mixer to flight-media-mixer (1bd4c46df). Voice effect chains and buses were added. |
| `native/desktop-text/system-font-style.patch` and `native/desktop-text-canvas/flight-canvas.patch` | `opentype_backend.rs` was rewritten for hinting and raster options (7457f78ec, 42b98d92f). |
| `native/desktop-filters/wgpu-glsl.patch` | `flight-ffi/Cargo.toml` and `Cargo.lock` only. |

### Structural: the FFI host refactor

`host_seam.rs` gained 1028 lines and lost 269. It now has native loop owners, SDL GL and WGPU owners, and window position on open. These patches need rebasing:

- `native/desktop-window/winit-reuse-event-loop.patch`. Check first whether the explicit native loop owners (4108248e1) replace it.
- `native/desktop-window/multiple-native-windows.patch`.
- `native/desktop-window/sdl-context-loss.patch`.

## New upstream capability relevant here

- `host-openal`, a default-off feature that reaches the OpenAL Soft engine from C, loaded at run time (4e028a940, 5415fdc16). This bears on lime-flight's OpenAL emulation and on the open native story for stock OpenFL over lime-flight.
- Native FLAC and Ogg Opus decoding through the audio host.
- GL blend modes registered from C, and shape command streams rebuilt token by token (349977154).
- Per-voice effect chains, buses, sends, and a listener with emitters on the software mixer and the web host.

## Re-pin procedure

Same as the 27d2 re-pin: see `agents/flight-repin-27d2.md`.
1. Slice by area: text, window and host, and the rest.
2. Each builder rebases or drops its patches until the strict apply is 0 CONFLICT.
3. Integration runs the same gate set.
