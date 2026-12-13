# Lime 8.3.2 behavior fixtures

Run from the repository root with Haxe 4.3.7 and Python 3. Use separate
haxelib registries for stock Lime and lime-flight. Capture requires the
pinned Lime 8.3.2 release. The compile-time guard checks the resolved
class path and the committed source digest. The fixture runner accepts
capture output only from a guarded probe build.

Each JSON fixture records the observations for one target. The HTTP server
listens on loopback and Chromium reads from the same origin. Desktop capture
needs an Xvfb display with OpenGL support. Chromium uses SwiftShader for its
WebGL context. Both capture paths require `EXT_texture_filter_anisotropic`.

## Measured coverage

The shared suite previously sampled **8 of 19 public packages (42.1%)**, with
38 matching case and target pairs. This expansion adds one case per previously
unsampled package, in descending order of declaration count in the hxcpp
profile of the [Lime 8.3.2 public API snapshot](../../fixtures/lime-8.3.2-public-api.json).
The package counts include declarations for features exercised on a different
target, such as HowlerJS. One fixture case is a named JSON object with one or
more observations. Each target column counts whole cases matching stock Lime.
A dash marks a case outside that target's shared suite.

| Guarded case | Public package | Observations captured | eval | hl | cpp | Chromium |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| `async` | `lime.app` | Future/Promise progress, chaining, late completion and errors | 1 | 1 | 1 | 1 |
| `assets` | `lime.utils` | Manifest decode, lookup, text load and library removal | 1 | 1 | 1 | 1 |
| `http` | `lime.net` | Loopback status, headers, text and missing-response callbacks | — | 1 | 1 | 1 |
| `audio` | `lime.media` | PCM buffer format and disposal, plus AudioSource state and completion on desktop and Chromium | 1 | 1 | 1 | 1 |
| `window` | `lime.ui` | Initial size, title, resizable flag and a one-shot resize listener | — | 1 | 1 | 1 |
| `system` | `lime.system` | Endianness, timer and clipboard updates | 1 | 1 | 1 | 1 |
| `bytes` | `lime.utils` | Byte offsets, shared storage, view endianness and DataPointer offsets | 1 | 1 | 1 | 1 |
| `image` | `lime.graphics` | Pixel fills, edits, cloning and copies | 1 | 1 | 1 | 1 |
| `math` | `lime.math` | Rectangle boundaries, aliased matrix storage, vector output and alpha table | 1 | 1 | 1 | 1 |
| `uri` | `lime.net` | Relative and absolute URI paths, flags and repeated encoded query values | 1 | 1 | 1 | 1 |
| `gl` | `lime.graphics.opengl` (877) | GL buffer binding and lifetime, scissor state | — | 1 | 1 | 1 |
| `glExtensions` | `lime.graphics.opengl.ext` (540) | Anisotropy tokens and limit, unknown extension lookup | — | 1 | 1 | 1 |
| `tools` | `lime.tools` (388) | Dependency cloning and independent mutation | 1 | 1 | 1 | 1 |
| `openal` | `lime.media.openal` (340) | Mono PCM upload, metadata and buffer lifetime | — | 1 | 1 | — |
| `harfbuzz` | `lime.text.harfbuzz` (290) | UTF-8 byte clusters and inferred segment properties | — | 1 | 1 | — |
| `cairo` | `lime.graphics.cairo` (242) | Image surface layout and pixels after clipped paint | — | 1 | 1 | — |
| `vorbis` | `lime.media.vorbis` (58) | Chained stream metadata, PCM seek and exact decoded bytes | — | 1 | 1 | — |
| `curl` | `lime.net.curl` (41) | Date parsing, URL escaping and handle cloning | — | 1 | 1 | — |
| `font` | `lime.text` (36) | Glyph lookup, advance and height from the bundled font | — | 1 | 1 | — |
| `howler` | `lime.media.howlerjs` (35) | WAV codec support, master volume and unloaded sound state | — | — | — | 1 |
| `oauth` | `lime.net.oauth` (27) | Consumer identity, version changes and access token fields | 1 | 1 | 1 | 1 |
| **Passing cases** | | | **10/10** | **20/20** | **20/20** | **15/15** |

The shared suite now has **65 matching case and target pairs** and samples
**19 of 19 public packages (100%)** across the four targets. The 11 packages
with zero coverage in the previous shared suite are the rows with declaration
counts above. Every package now has at least one guarded shared fixture.
This percentage measures package breadth. The coverage of methods and edge
cases within each package has no measured denominator. For the separate API
signature audit and prior dedicated behavior probes, see
[Lime progress and evidence](../../../agents/remaining-work.md#lime-behavior-fixture-audit).

## Reference capture

Set `LIME_ROOT` to the pinned release. Select the stock registry with
`HAXELIB_PATH` and make the reference Lime native libraries available to the
runtime on Linux.

```sh
mkdir -p build/lime-behavior/reference-web
export LD_LIBRARY_PATH="$LIME_ROOT/ndll/Linux64${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export LIBGL_ALWAYS_SOFTWARE=1 SDL_AUDIODRIVER=dummy ALSOFT_DRIVERS=null

python3 test/harness/lime/check-behavior.py capture eval -- \
  haxe -cp test/harness/lime -cp test/harness/src -lib lime -D tools \
  -D harness_lime_capture -main LimeBehaviorProbe --interp

haxe -cp test/harness/lime -cp test/harness/src -lib lime -D tools \
  -D desktop -D linux -D lime_cffi -D lime_curl -D lime_openal -D lime_vorbis \
  -D lime_opengl -D lime_cairo -D lime_freetype -D lime_harfbuzz \
  -dce full --macro "keep('haxe.io.Bytes')" \
  -D harness_lime_capture -main LimeBehaviorProbe \
  -hl build/lime-behavior/reference.hl
python3 test/harness/lime/check-behavior.py capture hl -- \
  xvfb-run -a hl build/lime-behavior/reference.hl

haxe -cp test/harness/lime -cp test/harness/src -lib lime -D tools \
  -D desktop -D linux -D lime_cffi -D lime_curl -D lime_openal -D lime_vorbis \
  -D lime_opengl -D lime_cairo -D lime_freetype -D lime_harfbuzz \
  -D harness_lime_capture -main LimeBehaviorProbe \
  -cpp build/lime-behavior/reference-cpp
python3 test/harness/lime/check-behavior.py capture cpp -- \
  xvfb-run -a build/lime-behavior/reference-cpp/LimeBehaviorProbe

haxe -cp test/harness/lime -cp test/harness/src -lib lime -D tools \
  -D html5 -D web -D lime_webgl -D lime_canvas -D lime_howlerjs \
  -D harness_lime_capture -main LimeBehaviorProbe \
  -js build/lime-behavior/reference-web/app.js
python3 test/harness/lime/check-behavior.py capture chromium -- \
  chromium build/lime-behavior/reference-web/app.js "$LIME_ROOT/dependencies/howler.min.js"
```

Capture updates the corresponding JSON under
[`test/fixtures/lime-behavior`](../../fixtures/lime-behavior). Keep the target
files because typed primitives and DataView storage differ in stock Lime on
eval, native, and browser. The Chromium capture validates the digest of the
Howler script supplied by Lime 8.3.2 before serving it.
The HashLink build retains `Bytes.toString()` for Lime's dynamic asset text
conversion. Full dead-code elimination drops the unused OAuth nonce digest
and its `fmt.hdll` dependency.

## Candidate comparison

Select the Flight registry and supply the pinned Flight-hx checkout
(`FLIGHT_HX_ROOT`) and extracted desktop SDK (`FLIGHT_SDK`). Eval uses the
interpreter-compatible Flight haxelib from the OpenFL harness.

```sh
python3 test/harness/lime/check-behavior.py compare eval -- \
  haxe test/harness/lime/candidate.hxml -cp test/harness/lime -cp shared/src \
  -lib flight -main LimeBehaviorProbe --interp

for target in hl cpp; do
  node scripts/build-flight-app.mjs "$target" "$FLIGHT_SDK" test/harness/lime \
    LimeBehaviorProbe "build/lime-behavior/$target" "" test/harness/lime/candidate-native.hxml
done
node scripts/build-flight-app.mjs web "$FLIGHT_SDK" test/harness/lime \
  LimeBehaviorProbe build/lime-behavior/web "" test/harness/lime/candidate-web.hxml

export OPENFL_FLIGHT_TEST_BACKEND=sdl SDL_AUDIO_DRIVER=dummy
LD_LIBRARY_PATH="$PWD/build/lime-behavior/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
  python3 test/harness/lime/check-behavior.py compare hl -- \
  xvfb-run -a hl build/lime-behavior/hl/app.hl
LD_LIBRARY_PATH="$PWD/build/lime-behavior/cpp${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
  python3 test/harness/lime/check-behavior.py compare cpp -- \
  xvfb-run -a build/lime-behavior/cpp/LimeBehaviorProbe
python3 test/harness/lime/check-behavior.py compare chromium -- \
  chromium build/lime-behavior/web/app.mjs
```
