# Lime 8.3.2 behavior fixtures

Run from the repository root with Haxe 4.3.7 and Python 3. Use separate
haxelib registries for stock Lime and lime-flight. Capture requires the
pinned Lime 8.3.2 release. The compile-time guard checks the resolved
class path and the committed source digest. The fixture runner accepts
capture output only from a guarded probe build.

The same probe records Future and Promise callbacks, asset library lookup
and unload, manifest decoding, byte views and pointer offsets, image fills
and copies, rectangle and matrix behavior, URI parsing, audio buffer state,
window properties and events, clipboard state and updates, and HTTP results.
Window, AudioSource, and HTTP cases run on desktop and Chromium. Eval runs
the cases that need no window or HTTP event loop. The HTTP server listens on
loopback and Chromium reads from the same origin. Native clipboard checks
run inside Xvfb.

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
  -D lime_opengl -D harness_lime_capture -main LimeBehaviorProbe \
  -hl build/lime-behavior/reference.hl
python3 test/harness/lime/check-behavior.py capture hl -- \
  xvfb-run -a hl build/lime-behavior/reference.hl

haxe -cp test/harness/lime -cp test/harness/src -lib lime -D tools \
  -D desktop -D linux -D lime_cffi -D lime_curl -D lime_openal -D lime_vorbis \
  -D lime_opengl -D harness_lime_capture -main LimeBehaviorProbe \
  -cpp build/lime-behavior/reference-cpp
python3 test/harness/lime/check-behavior.py capture cpp -- \
  xvfb-run -a build/lime-behavior/reference-cpp/LimeBehaviorProbe

haxe -cp test/harness/lime -cp test/harness/src -lib lime -D tools \
  -D html5 -D web -D lime_webgl -D lime_canvas \
  -D harness_lime_capture -main LimeBehaviorProbe \
  -js build/lime-behavior/reference-web/app.js
python3 test/harness/lime/check-behavior.py capture chromium -- \
  chromium build/lime-behavior/reference-web/app.js
```

Capture updates the corresponding JSON under
[`test/fixtures/lime-behavior`](../../fixtures/lime-behavior). Keep the target
files because typed primitives and DataView storage differ in stock Lime on
eval, native, and browser.

## Candidate comparison

Select the Flight registry and supply the pinned Flight-hx checkout
(`FLIGHT_HX_ROOT`) and extracted desktop SDK (`FLIGHT_SDK`). Eval uses the
interpreter-compatible Flight haxelib from the OpenFL harness.

```sh
python3 test/harness/lime/check-behavior.py compare eval -- \
  haxe test/harness/lime/candidate.hxml -cp test/harness/lime -cp shared/src \
  -lib flight -main LimeBehaviorProbe --interp

for target in hl cpp web; do
  node scripts/build-flight-app.mjs "$target" "$FLIGHT_SDK" test/harness/lime \
    LimeBehaviorProbe "build/lime-behavior/$target" "" test/harness/lime/candidate.hxml
done

LD_LIBRARY_PATH="$PWD/build/lime-behavior/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
  python3 test/harness/lime/check-behavior.py compare hl -- \
  xvfb-run -a hl build/lime-behavior/hl/app.hl
LD_LIBRARY_PATH="$PWD/build/lime-behavior/cpp${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
  python3 test/harness/lime/check-behavior.py compare cpp -- \
  xvfb-run -a build/lime-behavior/cpp/LimeBehaviorProbe
python3 test/harness/lime/check-behavior.py compare chromium -- \
  chromium build/lime-behavior/web/app.mjs
```
