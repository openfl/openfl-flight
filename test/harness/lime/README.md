# Lime compatibility fixtures

## Lime 8.4 transition

The new compatibility target is Lime 8.4.0-rc.1. The OpenFL target is 9.5.2.
The [public API snapshot](../../fixtures/lime-8.4.0-public-api.json) and
[guarded behavior captures](../../fixtures/lime-behavior-8.4.0) sit beside the
8.3.2 baselines while the 8.4 work lands. The release, source and offline
dependency hashes are recorded in [the source pins](../vendored-sources.json).

To capture or compare the 8.4 API, add `--lime-version 8.4.0-rc.1` to
`scripts/check-public-api.mjs --lime-reference` or `--lime-api`. Keep the
release source outside this checkout for guarded Haxe captures. The initial API
audit counted these missing or changed declarations before the focused
adapter fixes in Event, Future and Promise.

| Owner | hxcpp match / expected | JavaScript match / expected |
| --- | ---: | ---: |
| builder | 3,589/4,315 | 1,981/2,700 |
| builder2 | 284/480 | 284/480 |
| builder3 | 2,139/2,673 | 2,040/2,558 |
| **Total** | **6,012/7,468** | **4,305/5,738** |

The largest hxcpp declaration gaps were Vulkan (692), media (204), UI
(181), networking (101), system (83) and tools (61). The checker prints each
package's totals and each missing or changed signature.

For the 8.4 behavior captures, use the commands below with the 8.4 release and
add `-D lime=8.4.0-rc.1 -D harness_lime_840` to the reference and candidate
builds. For the stock native build also supply `-D lime_sdl_sound` so the
HashLink types match the release libraries. Add `--lime-version 8.4.0-rc.1`
before the `capture` or `compare` argument to `check-behavior.py`.

### Vendored utest suite

`check-unit.py` makes a separate copy of the project with a structured reporter.
The source suite and utest remain byte-identical to their pinned inputs.
The gate includes tests that report passing results on the guarded stock
release and checks those same case IDs on lime-flight. Failed and ignored
stock results remain in the output. The offline project filters the two
public TLS tests and the public WebSocket test so local runs require only
loopback servers.

```sh
python3 test/harness/lime/check-unit.py prepare build/lime-unit/stock --reference
# In the generated stock project and its isolated haxelib registry:
xvfb-run -a haxelib run lime test linux -hl -release -Dtravis
# Capture stdout in the stock log and repeat per target. Then, from the repository root:
python3 test/harness/lime/check-unit.py prepare build/lime-unit/flight --stock-log "$STOCK_LOG"
# In the generated Flight project and its isolated haxelib registry:
xvfb-run -a haxelib run lime test linux -hl -release -Dtravis
# After recording the Flight log, from the repository root:
python3 test/harness/lime/check-unit.py compare "$STOCK_LOG" "$FLIGHT_LOG"
```

Use `linux` without `-hl` for hxcpp. For Chromium, build or test `html5`
with `-Dtravis`, then pass the URL of the served output to
`run-unit-chromium.mjs`. Set `CHROMIUM` to the browser executable. For eval,
use `haxe --interp` from the generated project with the prepared `src`, utest,
and the appropriate Lime source on the class path. For stock eval also add
the harness source and `-D harness_lime_unit_reference`. Use `--classes` with
`prepare` and `compare` to reproduce a class subset.

#### Measured unit results

| Target | Stock pass | Stock fail | Stock skip | Flight pass / stock-passing tests compared |
| --- | ---: | ---: | ---: | ---: |
| Eval, 30 portable classes | 530 | 25 | 0 | 501/530 |
| HashLink, five paired classes | 124 | 0 | 0 | 123/124 |
| Chromium, full registered suite | 1,089 | 2 | 1 | 651/1,089 |

The Chromium candidate's compilable subset emitted 724 stock-passing case
IDs. Of these, 651 passed and 73 failed. The first full build reported errors
in 52 test source files. Excluding those classes left 358 stock-passing cases
without a candidate build. Seven more did not emit a candidate result. Eval
exercises 30 classes selected for hand-run coverage. The eval rate for those
classes is **94.5%**. There is insufficient paired execution for an overall
Lime 8.4 behavior percentage.

| Paired HashLink class | Flight pass / stock pass |
| --- | ---: |
| `app.EventTest` | 31/31 |
| `app.FutureTest` | 32/33 |
| `app.PromiseTest` | 20/20 |
| `net.URIParserTest` | 31/31 |
| `utils.Base64Test` | 9/9 |

The candidate does not emit the native `FutureTest` assertion that image and
sound decoding proceeds while a user future has occupied a worker. In the
separate app/UI run, `FrameOptionsTest` passed all four stock HashLink cases.
The candidate build failed on missing `BusyWaitMode`, `FrameOptions`,
`FrameProfile`, and `TimePrecision`. Stock and candidate both passed the
window-creation recovery smoke and its startup-error diagnostic.

<details>
<summary>Eval results by class</summary>

| Test class | Flight pass / stock pass | Stock fail | Stock skip |
| --- | ---: | ---: | ---: |
| `app.EventTest` | 31/31 | 0 | 0 |
| `app.FutureTest` | 25/25 | 0 | 0 |
| `app.PromiseTest` | 14/14 | 1 | 0 |
| `math.ARGBTest` | 18/22 | 0 | 0 |
| `math.BGRATest` | 20/22 | 0 | 0 |
| `math.ColorMatrixTest` | 9/13 | 0 | 0 |
| `math.Matrix3Test` | 36/36 | 0 | 0 |
| `math.Matrix4Test` | 41/53 | 0 | 0 |
| `math.RGBATest` | 20/22 | 0 | 0 |
| `math.RectangleTest` | 25/29 | 0 | 0 |
| `math.Vector2Test` | 16/16 | 0 | 0 |
| `math.Vector4Test` | 24/25 | 0 | 0 |
| `net.URIParserTest` | 31/31 | 0 | 0 |
| `utils.ArrayBufferTest` | 2/2 | 0 | 0 |
| `utils.AssetBundleTest` | 6/6 | 8 | 0 |
| `utils.AssetCacheTest` | 0/0 | 1 | 0 |
| `utils.AssetManifestTest` | 9/9 | 15 | 0 |
| `utils.Base64Test` | 9/9 | 0 | 0 |
| `utils.BytesTest` | 9/9 | 0 | 0 |
| `utils.DataViewTest` | 6/6 | 0 | 0 |
| `utils.Float32ArrayTest` | 15/15 | 0 | 0 |
| `utils.Float64ArrayTest` | 13/13 | 0 | 0 |
| `utils.Int16ArrayTest` | 19/19 | 0 | 0 |
| `utils.Int32ArrayTest` | 19/19 | 0 | 0 |
| `utils.Int8ArrayTest` | 23/23 | 0 | 0 |
| `utils.ObjectPoolTest` | 16/16 | 0 | 0 |
| `utils.UInt16ArrayTest` | 9/9 | 0 | 0 |
| `utils.UInt32ArrayTest` | 13/13 | 0 | 0 |
| `utils.UInt8ArrayTest` | 9/9 | 0 | 0 |
| `utils.UInt8ClampedArrayTest` | 14/14 | 0 | 0 |

</details>

Stock Chromium's two failures were both in `app.HTML5FrameRateTest`. One run
counted 44 updates across 43 animation frames at 30 fps. The other received a
worker result after 1,253 ms on a 0.5 fps idle loop. Its dependent re-entrant
frame test was skipped. See [the upstream notes](../../../agents/lime-upstream.md)
for the environment and proposed coverage.

| Focused Chromium class | Flight pass / stock pass |
| --- | ---: |
| `app.EventTest` | 31/31 |
| `app.FutureTest` | 25/25 |
| `net.URIParserTest` | 31/31 |
| `utils.Base64Test` | 9/9 |

## Lime 8.3.2 fixture workflow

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
