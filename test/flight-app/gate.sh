#!/bin/sh
set -eu

# ROYALE_HOME (the Apache Royale royale-asjs directory) runs the SWC and AS3 steps, which then need
# OPENFL_AS3_SAMPLES (the openfl-samples-as3 checkout) and OPENFL_AS3_GENERATOR (the generator-openfl checkout)
if [ -n "${ROYALE_HOME:-}" ]; then
  : "${OPENFL_AS3_SAMPLES:?Set OPENFL_AS3_SAMPLES to the openfl-samples-as3 checkout}"
  : "${OPENFL_AS3_GENERATOR:?Set OPENFL_AS3_GENERATOR to the generator-openfl checkout}"
fi
: "${OPENFL_NPM_REFERENCE:?Set OPENFL_NPM_REFERENCE to the extracted openfl@9.5.2 package}"
: "${SUITE_PINS:?Set SUITE_PINS to the directory of OpenFL suite archives pinned in test/harness/vendored-sources.json}"

cd "$(dirname "$0")/../.."
# The gate takes the registrations a user makes (README, Get started): openfl and lime from this clone and flight, the
# flight 0.8.0 release (or a flight-hx clone at its tag). The browser builds compile against its bindings; lime-flight's
# tools build Flight's desktop package once from flight-hx (lime/tools/flight/flight-producer.mjs), or reuse the cached
# build (lime/tools/flight/flight-native.mjs).
FLIGHT_HX_ROOT=$(haxelib libpath flight)
FLIGHT_WEB_PACKAGE=$FLIGHT_HX_ROOT
FLIGHT_DESKTOP_PACKAGE=$(node lime/tools/flight/flight-native.mjs --hashlink)
# HashLink applications run on the runtime lime-flight's tools build from lime/native/hashlink (copied beside each one), so
# the gate needs no HashLink installed; FLIGHT_HL_RUNTIME names another hl to run them on
FLIGHT_HL_RUNTIME=${FLIGHT_HL_RUNTIME:-$(node lime/tools/flight/hashlink-runtime.mjs)/hl}
export FLIGHT_HX_ROOT FLIGHT_WEB_PACKAGE FLIGHT_DESKTOP_PACKAGE FLIGHT_HL_RUNTIME
# Chromium needs a display for its GPU process, which is the raster path most users run; without one it falls back
# to software raster, which hides GPU-only differences. Give browser steps an Xvfb display when there is none.
browser_display=""
if [ -z "${DISPLAY:-}" ] && command -v xvfb-run >/dev/null 2>&1; then browser_display="xvfb-run -a"; fi
out="${FLIGHT_GATE_OUT:-$PWD/build/test/flight-app}"
api_status=0
node scripts/check-public-api.mjs "$OPENFL_NPM_REFERENCE" "$out/public-api-diff.txt" || api_status=$?
# lime-flight's Lime 8.4.0 public API on every profile, against the committed snapshot (no Lime release needed)
lime_api_status=0
node scripts/check-public-api.mjs --lime-api lime "$out/lime-public-api-diff.txt" || lime_api_status=$?
node scripts/check-flight-source-patches.mjs "$FLIGHT_HX_ROOT"
node scripts/check-user-build-env.mjs
# C++ builds run on the pinned libhxcpp, set up as lime setup does it
node scripts/check-libhxcpp-pin.mjs
# The npm package's Haxe entry with the package build's own class paths and defines: it needs no npm reference, Royale
# or AS3 setup, so the npm route's Haxe side runs on every machine (the full build below needs the reference)
node scripts/npm/check-haxe.mjs "$FLIGHT_HX_ROOT"
# The compatibility harness, every scenario against the fixtures captured from stock OpenFL 9.6.0 with Lime 8.4.0, on
# the three targets Flight runs (test/harness/README.md): HashLink and hxcpp through lime-flight's tools, and Chromium.
# Chromium's socket path must fit in a short TMPDIR.
HARNESS_OUT="$out/harness-hl" bash test/harness/compare-native.sh hl
# openfl's own Flight C externs against the package that run just built, and no flight.nativeapi in lime or openfl
node scripts/check-flight-native-externs.mjs
HARNESS_OUT="$out/harness-cpp" bash test/harness/compare-native.sh cpp
# A geom call that throws gives back the pooled Flight values it took (FlightGeometryScope), on both native targets
GEOM_SCOPE_OUT="$out/geom-scope-hl" bash test/geom-scope/run.sh hl
GEOM_SCOPE_OUT="$out/geom-scope-cpp" bash test/geom-scope/run.sh cpp
# BitmapData.draw of a text field draws the formats just set on it, with no stage render between (TextField's
# deferred format sync), on a stage and never on one
TEXT_FORMAT_DRAW_OUT="$out/text-format-draw-hl" bash test/text-format-draw/run.sh hl
TEXT_FORMAT_DRAW_OUT="$out/text-format-draw-cpp" bash test/text-format-draw/run.sh cpp
# An application build has lime-openalsoft and not lime-openal, and Lime's OpenAL Soft API compiles in it
OPENALSOFT_DEFINE_OUT="$out/openalsoft-define-hl" bash test/openalsoft-define/run.sh hl
OPENALSOFT_DEFINE_OUT="$out/openalsoft-define-cpp" bash test/openalsoft-define/run.sh cpp
harness_tmp=$(mktemp -d /tmp/hx.XXXXXX)
TMPDIR="$harness_tmp" node test/harness/run-js-esm.mjs --flight-root "$FLIGHT_HX_ROOT" --package all \
  --browser "${CHROMIUM:-chromium}" --out-dir "$out/harness-esm"
rm -rf "$harness_tmp"
# Lime 8.4.0's own unit suite on lime-flight, every case stock passes in the committed stock results (recorded with
# OpenAL Soft's null output), on HashLink and hxcpp with SDL's dummy output, so audio plays on both sides
LIME_UNIT_OUT="$out/lime-unit-hl" bash test/harness/lime/gate-unit.sh hl
LIME_UNIT_OUT="$out/lime-unit-cpp" bash test/harness/lime/gate-unit.sh cpp
# Lime 8.4.0's tools tests on lime-flight's tools, every test stock's own tools pass in the committed stock result,
# with stock's templates, utest, hxp and format from the pinned archives
LIME_TOOLS_OUT="$out/lime-tools" bash test/harness/lime/gate-tools.sh
# OpenFL 9.6.0's own utest suite, every project, against the committed stock results of the matching runtime:
# openfl-flight on SDL HashLink, SDL hxcpp and Chromium, and stock OpenFL over lime-flight in Chromium (the npm route
# runs below, once the package is built)
bash test/harness/openfl-suite/gate-suite.sh flight-sdl-hl "$out/openfl-suite-hl"
bash test/harness/openfl-suite/gate-suite.sh flight-sdl-cpp "$out/openfl-suite-cpp"
$browser_display bash test/harness/openfl-suite/gate-suite.sh flight-chromium "$out/openfl-suite-chromium"
$browser_display bash test/harness/openfl-suite/gate-suite.sh flight-lime-chromium "$out/openfl-suite-lime-chromium"
# Stock OpenFL 9.6.0 over lime-flight through the lime tools: the generated entry code must compile against stock
# OpenFL, lime test html5 must serve with no other haxelib, and the document must reach the stage, in the browser and
# on HashLink and hxcpp
if [ -n "${OPENFL_REFERENCE:-}" ]; then
  sh test/flight-app/check-stock-openfl-tools.sh "$OPENFL_REFERENCE" html5
  sh test/flight-app/check-stock-openfl-tools.sh "$OPENFL_REFERENCE" hl
  sh test/flight-app/check-stock-openfl-tools.sh "$OPENFL_REFERENCE" cpp "$(haxelib libpath hxcpp)"
else
  echo "SKIP stock OpenFL through lime-flight's tools: set OPENFL_REFERENCE to the stock OpenFL 9.6.0 haxelib directory"
fi
# openfl-flight through the lime tools as an application project builds it, reading openfl's include.xml (the
# builds above this use hxml and never read it): a stale haxelib in include.xml broke every HaxeFlixel build
sh test/flight-app/check-stock-openfl-tools.sh "$PWD/openfl" html5
sh test/flight-app/check-stock-openfl-tools.sh "$PWD/openfl" hl
# Rebuilding one application, HashLink then hxcpp and both again, leaves the cached Flight package as it was built
sh test/flight-app/check-native-cache-sequence.sh "$PWD/openfl" "$(haxelib libpath hxcpp)"
# Lime's default icon on each target, as stock Lime 8.4.0's tools write it
sh test/flight-app/check-default-icon.sh
# A custom SVG icon's html5 favicon, drawn like stock's without a native build
sh test/flight-app/check-svg-favicon.sh
sh test/flight-app/check-asset-list.sh
# Shared-cache pruning keeps entries another checkout may be using
node test/flight-app/check-cache-pruning.mjs
node test/harness/native-dns-loopback.mjs "${HAXE_COMMAND:-haxe}" -cp openfl/src -cp test/harness/probes --run DnsResolverProbe
sh test/flight-app/check-haxelib-wrap.sh web "$out/consumer-wrap-web"
sh test/flight-app/check-haxelib-wrap.sh web-package "$out/consumer-wrap-package"
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app BrowserFlightSmoke "$out/web" test/flight-app/assets
$browser_display node test/flight-app/check-web.mjs "$out/web"
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app AssetStartupProbe "$out/asset-startup" test/flight-app/asset-startup
$browser_display node test/flight-app/check-web.mjs "$out/asset-startup" --asset-startup
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/display-smoke/src FileReferenceTransferSmoke "$out/file-reference"
$browser_display node test/display-smoke/file-reference-loopback.mjs browser "${CHROMIUM:-chromium}" "$out/file-reference/app.mjs"
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/harness/probes URLLoaderCancellationProbe "$out/url-loader"
$browser_display node test/harness/native-http-host.mjs --browser "${CHROMIUM:-chromium}" "$out/url-loader/app.mjs"
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/harness/probes WebXMLSocketProbe "$out/xml-socket"
$browser_display node test/harness/web-xml-socket.mjs --browser "${CHROMIUM:-chromium}" "$out/xml-socket/app.mjs"
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/harness/probes WebSoundSamplesProbe "$out/web-sound-samples"
node test/harness/web-sound-capture.mjs "$out/web-sound-samples/app.mjs"
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app PublicTextWebSmoke "$out/public-text" openfl/assets/fonts
$browser_display node test/flight-app/check-web.mjs "$out/public-text" --public-text
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/display-smoke/src BrowserEmbeddedFontSmoke "$out/embedded-font" openfl/assets/fonts
$browser_display node test/flight-app/check-web.mjs "$out/embedded-font" --embedded-font
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app PublicStageWebSmoke "$out/public-stage"
$browser_display node test/flight-app/check-web.mjs "$out/public-stage" --public-stage
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app PublicStageTouchProbe "$out/public-stage-touch"
$browser_display node test/flight-app/check-web.mjs "$out/public-stage-touch" --public-stage-touch
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app PublicBrowserStageContactProbe "$out/public-stage-contact"
$browser_display node test/flight-app/check-web.mjs "$out/public-stage-contact" --public-stage-contact
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app PublicStageFullscreenWebSmoke "$out/public-stage-fullscreen"
$browser_display node test/flight-app/check-web.mjs "$out/public-stage-fullscreen" --public-stage-fullscreen
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app PublicClipboardProbe "$out/public-clipboard"
$browser_display node test/flight-app/check-web.mjs "$out/public-clipboard" --public-clipboard
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app PublicRenderEventWebSmoke "$out/public-render-event"
$browser_display node test/flight-app/check-web.mjs "$out/public-render-event" --public-render-event
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/display-smoke/src NativeCachedRenderEventProbe "$out/cached-render-event"
$browser_display node test/flight-app/check-web.mjs "$out/cached-render-event" --cached-render-event
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/display-smoke/src StaticTextDisplayProbe "$out/static-text-display"
$browser_display node test/flight-app/check-web.mjs "$out/static-text-display" --public-render-event
for sample in PublicAlternateRenderEventWebSmoke PublicDomRenderEventWebSmoke PublicRenderEligibilityWebSmoke PublicStageAppearanceWebSmoke NestedBitmapCacheWebSmoke; do
  node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app "$sample" "$out/$sample"
  $browser_display node test/flight-app/check-web.mjs "$out/$sample" --public-render-event
done
# A window of width 0 and height 0 fills the page and follows the browser's resizes, in OpenFL and in Lime
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app PageFillResizeWebProbe "$out/page-fill-openfl"
$browser_display node test/flight-app/check-web.mjs "$out/page-fill-openfl" --page-fill-resize
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app LimePageFillResizeWebProbe "$out/page-fill-lime" "" test/flight-app/lime-web.hxml lime
$browser_display node test/flight-app/check-web.mjs "$out/page-fill-lime" --page-fill-resize
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app PublicStageSamplingWebSmoke "$out/PublicStageSamplingWebSmoke" openfl/assets/fonts
$browser_display node test/flight-app/check-web.mjs "$out/PublicStageSamplingWebSmoke" --public-render-event
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/harness/probes Stage3DBufferProbe "$out/stage3d-web"
$browser_display node test/flight-app/check-web.mjs "$out/stage3d-web" --stage3d-buffers
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/harness/probes Stage3DPipelineStateProbe "$out/stage3d-pipeline"
$browser_display node test/flight-app/check-web.mjs "$out/stage3d-pipeline" --stage3d-pipeline
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/harness/probes Stage3DCompositionProbe "$out/stage3d-composition"
$browser_display node test/flight-app/check-web.mjs "$out/stage3d-composition" --stage3d
$browser_display node test/flight-app/check-web.mjs "$out/stage3d-composition" --stage3d-hidpi
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/harness/probes Stage3DDomProbe "$out/stage3d-dom" '' test/flight-app/lime-native-gl.hxml
$browser_display node test/flight-app/check-web.mjs "$out/stage3d-dom" --stage3d-dom
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/harness/probes Stage3DZoomProbe "$out/stage3d-zoom"
$browser_display node test/flight-app/check-web.mjs "$out/stage3d-zoom" --stage3d-zoom
$browser_display node test/flight-app/check-web.mjs "$out/stage3d-zoom" --stage3d-zoom-hidpi
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/harness/probes Stage3DVideoTextureProbe "$out/stage3d-video"
$browser_display node test/flight-app/check-web.mjs "$out/stage3d-video" --stage3d-video
for pair in StageScale9GradientStrokeProbe:scale9-gradient-strokes StageScale9BitmapStrokeProbe:scale9-bitmap-strokes \
  StageScale9ShaderFillProbe:scale9-shader-fills StageShaderTriangleProbe:shader-fill-triangles; do
  probe=${pair%%:*}
  node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app "$probe" "$out/$probe"
  for context in canvas webgl; do
    $browser_display node test/flight-app/check-web.mjs "$out/$probe" "--${pair##*:}" --query=$context
  done
done
# Browser checks with one probe each. The lime ones add lime-flight's classpath through the project HXML.
lime_hxml=test/flight-app/lime-native-gl.hxml
for entry in DisplayListContainmentProbe:display-list-containment:test/flight-app: \
  PublicStageZoomWebSmoke:public-stage-zoom:test/flight-app: TextFieldCommitProbe:text-field-commit:test/flight-app: \
  LimeHapticInputValuesProbe:lime-haptic-input-values:test/flight-app:$lime_hxml \
  SharedLimeBootstrapSmoke:shared-lime-bootstrap:test/flight-app:$lime_hxml \
  SharedLimeGamepadWebProbe:shared-lime-gamepad:test/flight-app:$lime_hxml \
  SharedLimeTouchSmoke:shared-lime-touch:test/flight-app:$lime_hxml \
  Stage3DProgramProbe:stage3d-program:test/harness/probes:$lime_hxml \
  WholeTransformAssignmentProbe:whole-transform-assignment:test/harness/probes:test/harness/probes/harness-src.hxml \
  LimeAudioSourceProbe:lime-audio:test/harness/probes:$lime_hxml \
  LimeHTML5AudioContextProbe:lime-audio:test/harness/probes:$lime_hxml; do
  probe=${entry%%:*}; rest=${entry#*:}; mode=${rest%%:*}; rest=${rest#*:}; source=${rest%%:*}; hxml=${rest#*:}
  node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" "$source" "$probe" "$out/$probe" '' $hxml
  if [ "$mode" = lime-audio ]; then node test/harness/write-pitch-wav.mjs "$out/$probe/assets/pitch.wav"; fi
  $browser_display node test/flight-app/check-web.mjs "$out/$probe" "--$mode"
done
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app StageScale9ShaderQuadProbe "$out/StageScale9ShaderQuadProbe"
$browser_display node test/flight-app/check-web.mjs "$out/StageScale9ShaderQuadProbe" --scale9-shader-quads-swiftshader --query=canvas
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app PremultipliedUploadOrderProbe "$out/PremultipliedUploadOrderProbe"
$browser_display node test/flight-app/check-web.mjs "$out/PremultipliedUploadOrderProbe" --premultiplied-upload-order
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app AlignedTextLinesProbe "$out/AlignedTextLinesProbe"
$browser_display node test/flight-app/check-web.mjs "$out/AlignedTextLinesProbe" --aligned-text-lines
# SwiftShader WebGL checks. These need a Chromium whose SwiftShader WebGL works; builder's container has none.
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/harness/probes Stage3DProfileParityProbe "$out/Stage3DProfileParityProbe"
for request in standard auto software matching reuse; do
  $browser_display node test/flight-app/check-web.mjs "$out/Stage3DProfileParityProbe" --stage3d-profile --query=mode=$request
done
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/harness/probes Stage3DTriangleProbe "$out/Stage3DTriangleProbe"
$browser_display node test/flight-app/check-web.mjs "$out/Stage3DTriangleProbe" --stage3d-triangle
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/harness/probes WebVideoAttachmentProbe "$out/video-attachment"
node test/harness/web-video-attachment.mjs "$out/video-attachment/app.mjs"
# SDL GL is the default desktop gate. Winit remains a separate smoke of the same Flight package.
unset WAYLAND_DISPLAY WAYLAND_SOCKET
sh test/flight-app/check-haxelib-wrap.sh native "$out/consumer-wrap-native"
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src Stage3DSdlHostProbe "$out/stage3d-sdl/hl"
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src Stage3DSdlHostProbe "$out/stage3d-sdl/cpp"
sdl_storage=$(mktemp -d)
trap 'rm -rf "$sdl_storage"' EXIT
LD_LIBRARY_PATH="$out/stage3d-sdl/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
  xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/stage3d-sdl/hl/app.hl" "$sdl_storage"
xvfb-run -a "$out/stage3d-sdl/cpp/Stage3DSdlHostProbe" "$sdl_storage"
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeStage3DCommandsSmoke "$out/stage3d-native/hl"
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeStage3DCommandsSmoke "$out/stage3d-native/cpp"
LD_LIBRARY_PATH="$out/stage3d-native/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
  xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/stage3d-native/hl/app.hl" "$sdl_storage"
xvfb-run -a "$out/stage3d-native/cpp/NativeStage3DCommandsSmoke" "$sdl_storage"
SDL_VIDEO_FORCE_EGL=1 LD_LIBRARY_PATH="$out/stage3d-native/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
  xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/stage3d-native/hl/app.hl" "$sdl_storage"
SDL_VIDEO_FORCE_EGL=1 xvfb-run -a "$out/stage3d-native/cpp/NativeStage3DCommandsSmoke" "$sdl_storage"
# Every lime-flight class, natively
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/flight-app Lime84Compile "$out/lime-8.4-api" "" test/flight-app/lime-8.4-api.hxml
# The same in the browser, with the HTML5 backend and without the native one, also as lime-flight's tools build it
# under stock OpenFL (lime-stock-openfl), whose code paths only that lane has
for lane in "" -stock; do
  node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app Lime84Compile "$out/lime-8.4-api-web$lane" "" "test/flight-app/lime-8.4-api-web$lane.hxml"
done
# HashLink's fmt library built from source beside an application that binds it, run on the HashLink runtime copied
# beside it (lime/native/hashlink, which has no fmt of its own) with nothing else on the library path
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/flight-app HashLinkFormatSmoke "$out/hashlink-fmt"
(cd "$out/hashlink-fmt" && env -u LD_LIBRARY_PATH ./hl app.hl)
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/flight-app LimeNativeGLSmoke "$out/lime-native-gl/hl" "" test/flight-app/lime-native-gl.hxml
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/flight-app LimeNativeGLSmoke "$out/lime-native-gl/cpp" "" test/flight-app/lime-native-gl.hxml
for force_egl in 0 1; do
  SDL_VIDEO_FORCE_EGL="$force_egl" LD_LIBRARY_PATH="$out/lime-native-gl/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/lime-native-gl/hl/app.hl" "$sdl_storage"
  SDL_VIDEO_FORCE_EGL="$force_egl" xvfb-run -a "$out/lime-native-gl/cpp/LimeNativeGLSmoke" "$sdl_storage"
done
# lime-flight's render context loss and restore through Lime's public listeners, with the loss forced through the host
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/flight-app LimeContextLossSmoke "$out/lime-context-loss/hl" "" test/flight-app/lime-context-loss.hxml
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/flight-app LimeContextLossSmoke "$out/lime-context-loss/cpp" "" test/flight-app/lime-context-loss.hxml
OPENFL_FLIGHT_TEST_BACKEND=sdl LD_LIBRARY_PATH="$out/lime-context-loss/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
  xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/lime-context-loss/hl/app.hl"
OPENFL_FLIGHT_TEST_BACKEND=sdl xvfb-run -a "$out/lime-context-loss/cpp/LimeContextLossSmoke"
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeTileRenderingSmoke "$out/tile-rendering/hl"
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeTileRenderingSmoke "$out/tile-rendering/cpp"
for backend in sdl winit; do
  OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/tile-rendering/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/tile-rendering/hl/app.hl" "$sdl_storage"
  OPENFL_FLIGHT_TEST_BACKEND="$backend" xvfb-run -a "$out/tile-rendering/cpp/NativeTileRenderingSmoke" "$sdl_storage"
done
OPENFL_FLIGHT_TEST_BACKEND=sdl SDL_VIDEO_FORCE_EGL=1 LD_LIBRARY_PATH="$out/tile-rendering/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
  xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/tile-rendering/hl/app.hl" "$sdl_storage"
OPENFL_FLIGHT_TEST_BACKEND=sdl SDL_VIDEO_FORCE_EGL=1 xvfb-run -a "$out/tile-rendering/cpp/NativeTileRenderingSmoke" "$sdl_storage"
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/flight-app NativeGraphicsConsumptionProbe "$out/graphics-consumption/hl"
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/flight-app NativeGraphicsConsumptionProbe "$out/graphics-consumption/cpp"
for backend in sdl winit; do
  OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/graphics-consumption/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/graphics-consumption/hl/app.hl" "$sdl_storage"
  OPENFL_FLIGHT_TEST_BACKEND="$backend" xvfb-run -a "$out/graphics-consumption/cpp/NativeGraphicsConsumptionProbe" "$sdl_storage"
done
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeImageCodecSmoke "$out/image-codecs/hl"
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeImageCodecSmoke "$out/image-codecs/cpp"
LD_LIBRARY_PATH="$out/image-codecs/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
  "${FLIGHT_HL_RUNTIME:-hl}" "$out/image-codecs/hl/app.hl" "$sdl_storage"
"$out/image-codecs/cpp/NativeImageCodecSmoke" "$sdl_storage"
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/flight-app AssetStartupProbe "$out/asset-startup-native/hl"
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/flight-app AssetStartupProbe "$out/asset-startup-native/cpp"
asset_fixtures="$PWD/test/flight-app/asset-startup"
LD_LIBRARY_PATH="$out/asset-startup-native/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
  "${FLIGHT_HL_RUNTIME:-hl}" "$out/asset-startup-native/hl/app.hl" "$asset_fixtures" "$PWD/openfl/assets/openfl.png"
"$out/asset-startup-native/cpp/AssetStartupProbe" "$asset_fixtures" "$PWD/openfl/assets/openfl.png"
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeBitmapOperationsSmoke "$out/bitmap-operations/hl"
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeBitmapOperationsSmoke "$out/bitmap-operations/cpp"
LD_LIBRARY_PATH="$out/bitmap-operations/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
  "${FLIGHT_HL_RUNTIME:-hl}" "$out/bitmap-operations/hl/app.hl"
"$out/bitmap-operations/cpp/NativeBitmapOperationsSmoke"
# BitmapData.draw parity: the portable path (Node), native Cairo (HashLink, hxcpp) and Chromium follow Flash.
draw_out="$out/portable-draw"
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/display-smoke/src PortableDrawProbe "$draw_out/web"
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src PortableDrawProbe "$draw_out/hl"
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src PortableDrawProbe "$draw_out/cpp"
(cd "$draw_out/web" && node app.mjs) > "$draw_out/portable.txt"
$browser_display node test/flight-app/check-web.mjs "$draw_out/web" --portable-draw "$draw_out/browser.txt"
LD_LIBRARY_PATH="$draw_out/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
  xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$draw_out/hl/app.hl" > "$draw_out/hl.txt"
xvfb-run -a "$draw_out/cpp/PortableDrawProbe" > "$draw_out/cpp.txt"
node test/display-smoke/check-portable-draw.mjs "$draw_out/portable.txt" "$draw_out/hl.txt" "$draw_out/browser.txt"
node test/display-smoke/check-portable-draw.mjs "$draw_out/portable.txt" "$draw_out/cpp.txt" "$draw_out/browser.txt"
mask_out="$out/bitmap-mask-capture"
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/harness/probes BitmapMaskCaptureProbe "$mask_out/web"
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes BitmapMaskCaptureProbe "$mask_out/hl"
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes BitmapMaskCaptureProbe "$mask_out/cpp"
$browser_display node test/flight-app/check-web.mjs "$mask_out/web" --bitmap-mask-capture
LD_LIBRARY_PATH="$mask_out/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
  xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$mask_out/hl/app.hl"
xvfb-run -a "$mask_out/cpp/BitmapMaskCaptureProbe"

node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeProcessSmoke "$out/native-process/hl"
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeProcessSmoke "$out/native-process/cpp"
LD_LIBRARY_PATH="$out/native-process/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
  "${FLIGHT_HL_RUNTIME:-hl}" "$out/native-process/hl/app.hl" "$sdl_storage"
"$out/native-process/cpp/NativeProcessSmoke" "$sdl_storage"

node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeDisplayFrameSmoke "$out/hl"
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeDisplayFrameSmoke "$out/cpp"
LD_LIBRARY_PATH="$out/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
  xvfb-run -a test/display-smoke/check-native.sh "${FLIGHT_HL_RUNTIME:-hl}" "$out/hl/app.hl"
xvfb-run -a test/display-smoke/check-native.sh "$out/cpp/NativeDisplayFrameSmoke"
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeDesktopPointerSmoke "$out/pointer/hl"
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeDesktopPointerSmoke "$out/pointer/cpp"
for backend in sdl winit; do
  OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/pointer/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    xvfb-run -a test/display-smoke/check-native.sh "${FLIGHT_HL_RUNTIME:-hl}" "$out/pointer/hl/app.hl"
  OPENFL_FLIGHT_TEST_BACKEND="$backend" xvfb-run -a test/display-smoke/check-native.sh "$out/pointer/cpp/NativeDesktopPointerSmoke"
done
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/flight-app PublicDesktopStageProbe "$out/public-stage-native/hl"
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/flight-app PublicDesktopStageProbe "$out/public-stage-native/cpp"
for backend in sdl winit; do
  OPENFL_FLIGHT_TEST_PUBLIC_STAGE=1 OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/public-stage-native/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    xvfb-run -a test/display-smoke/check-native.sh "${FLIGHT_HL_RUNTIME:-hl}" "$out/public-stage-native/hl/app.hl" "$PWD/openfl/assets/fonts/NotoSans-Regular.ttf"
  OPENFL_FLIGHT_TEST_PUBLIC_STAGE=1 OPENFL_FLIGHT_TEST_BACKEND="$backend" \
    xvfb-run -a test/display-smoke/check-native.sh "$out/public-stage-native/cpp/PublicDesktopStageProbe" "$PWD/openfl/assets/fonts/NotoSans-Regular.ttf"
done
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/flight-app PublicStageTouchProbe "$out/public-stage-touch-native/hl"
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/flight-app PublicStageTouchProbe "$out/public-stage-touch-native/cpp"
for backend in sdl winit; do
  OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/public-stage-touch-native/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    xvfb-run -a test/display-smoke/check-public-stage-touch.sh "${FLIGHT_HL_RUNTIME:-hl}" "$out/public-stage-touch-native/hl/app.hl"
  OPENFL_FLIGHT_TEST_BACKEND="$backend" \
    xvfb-run -a test/display-smoke/check-public-stage-touch.sh "$out/public-stage-touch-native/cpp/PublicStageTouchProbe"
done
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/flight-app PublicStageFullscreenDesktopProbe "$out/public-fullscreen-native/hl"
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/flight-app PublicStageFullscreenDesktopProbe "$out/public-fullscreen-native/cpp"
fullscreen_wm="$out/public-fullscreen-native/x11-wm"
${CC:-cc} -o "$fullscreen_wm" test/display-smoke/fullscreen-x11-wm.c -lX11
for route in sdl winit sdl-egl; do
  backend=$route
  if [ "$route" = sdl-egl ]; then
    backend=sdl
    export SDL_VIDEO_FORCE_EGL=1
  fi
  OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/public-fullscreen-native/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    xvfb-run -a sh test/display-smoke/check-fullscreen-x11.sh "$fullscreen_wm" "${FLIGHT_HL_RUNTIME:-hl}" "$out/public-fullscreen-native/hl/app.hl" "$sdl_storage"
  OPENFL_FLIGHT_TEST_BACKEND="$backend" \
    xvfb-run -a sh test/display-smoke/check-fullscreen-x11.sh "$fullscreen_wm" "$out/public-fullscreen-native/cpp/PublicStageFullscreenDesktopProbe" "$sdl_storage"
done
unset SDL_VIDEO_FORCE_EGL
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/flight-app PublicClipboardProbe "$out/public-clipboard-native/hl"
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/flight-app PublicClipboardProbe "$out/public-clipboard-native/cpp"
for backend in sdl winit; do
  OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/public-clipboard-native/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    xvfb-run -a test/display-smoke/check-public-clipboard.sh "${FLIGHT_HL_RUNTIME:-hl}" "$out/public-clipboard-native/hl/app.hl"
  OPENFL_FLIGHT_TEST_BACKEND="$backend" \
    xvfb-run -a test/display-smoke/check-public-clipboard.sh "$out/public-clipboard-native/cpp/PublicClipboardProbe"
done
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/flight-app PublicDesktopTextProbe "$out/public-text-native/hl"
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/flight-app PublicDesktopTextProbe "$out/public-text-native/cpp"
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src TextUnderlineCapture "$out/text-underline/hl"
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src TextUnderlineCapture "$out/text-underline/cpp"
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src GraphicsCommandOrderCapture "$out/graphics-order/hl"
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src GraphicsCommandOrderCapture "$out/graphics-order/cpp"
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes NativeURLLoaderLoopback "$out/url-loader-native/hl"
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes NativeURLLoaderLoopback "$out/url-loader-native/cpp"
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes NativeURLLoaderWireProbe "$out/url-loader-wire/hl"
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes NativeURLLoaderWireProbe "$out/url-loader-wire/cpp"
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes NativeSocketLoopback "$out/socket-native/hl"
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes NativeSocketLoopback "$out/socket-native/cpp"
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes NativeDatagramSocketLoopback "$out/datagram-native/hl"
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes NativeDatagramSocketLoopback "$out/datagram-native/cpp"
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src FileReferenceTransferSmoke "$out/file-reference-native/hl"
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src FileReferenceTransferSmoke "$out/file-reference-native/cpp"
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes NativeFileStreamProbe "$out/file-stream-native/hl"
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes NativeFileStreamProbe "$out/file-stream-native/cpp"
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes NativeSoundLoadingProbe "$out/sound-loading/hl"
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes NativeSoundLoadingProbe "$out/sound-loading/cpp"
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes NativeSoundPlaybackProbe "$out/sound-playback/hl"
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes NativeSoundPlaybackProbe "$out/sound-playback/cpp"
font="$PWD/openfl/assets/fonts/NotoSerif-Regular.ttf"
for backend in sdl winit; do
  OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/public-text-native/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    xvfb-run -a test/display-smoke/check-public-native-text.sh "$font" "${FLIGHT_HL_RUNTIME:-hl}" "$out/public-text-native/hl/app.hl"
  OPENFL_FLIGHT_TEST_BACKEND="$backend" \
    xvfb-run -a test/display-smoke/check-public-native-text.sh "$font" "$out/public-text-native/cpp/PublicDesktopTextProbe"
  OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/text-underline/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/text-underline/hl/app.hl" "$font"
  OPENFL_FLIGHT_TEST_BACKEND="$backend" \
    xvfb-run -a "$out/text-underline/cpp/TextUnderlineCapture" "$font"
  OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/graphics-order/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/graphics-order/hl/app.hl"
  OPENFL_FLIGHT_TEST_BACKEND="$backend" \
    xvfb-run -a "$out/graphics-order/cpp/GraphicsCommandOrderCapture"
  OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/url-loader-native/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    node test/harness/native-http-host.mjs xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/url-loader-native/hl/app.hl"
  OPENFL_FLIGHT_TEST_BACKEND="$backend" \
    node test/harness/native-http-host.mjs xvfb-run -a "$out/url-loader-native/cpp/NativeURLLoaderLoopback"
  OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/url-loader-wire/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/url-loader-wire/hl/app.hl" "$out/url-loader-wire"
  OPENFL_FLIGHT_TEST_BACKEND="$backend" \
    xvfb-run -a "$out/url-loader-wire/cpp/NativeURLLoaderWireProbe" "$out/url-loader-wire"
  OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/socket-native/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/socket-native/hl/app.hl" "$out/socket-native"
  OPENFL_FLIGHT_TEST_BACKEND="$backend" \
    xvfb-run -a "$out/socket-native/cpp/NativeSocketLoopback" "$out/socket-native"
  OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/datagram-native/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/datagram-native/hl/app.hl" "$out/datagram-native"
  OPENFL_FLIGHT_TEST_BACKEND="$backend" \
    xvfb-run -a "$out/datagram-native/cpp/NativeDatagramSocketLoopback" "$out/datagram-native"
  OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/file-reference-native/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    node test/display-smoke/file-reference-loopback.mjs native xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/file-reference-native/hl/app.hl"
  OPENFL_FLIGHT_TEST_BACKEND="$backend" \
    node test/display-smoke/file-reference-loopback.mjs native xvfb-run -a "$out/file-reference-native/cpp/FileReferenceTransferSmoke"
  OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/file-stream-native/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/file-stream-native/hl/app.hl" "$out/file-stream-native"
  OPENFL_FLIGHT_TEST_BACKEND="$backend" \
    xvfb-run -a "$out/file-stream-native/cpp/NativeFileStreamProbe" "$out/file-stream-native"
  OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/sound-loading/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    node test/harness/native-sound-loopback.mjs xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/sound-loading/hl/app.hl"
  OPENFL_FLIGHT_TEST_BACKEND="$backend" \
    node test/harness/native-sound-loopback.mjs xvfb-run -a "$out/sound-loading/cpp/NativeSoundLoadingProbe"
  OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/sound-playback/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    node test/harness/native-sound-capture.mjs xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/sound-playback/hl/app.hl"
  OPENFL_FLIGHT_TEST_BACKEND="$backend" \
    node test/harness/native-sound-capture.mjs xvfb-run -a "$out/sound-playback/cpp/NativeSoundPlaybackProbe"
done
node scripts/npm/build.mjs "$FLIGHT_HX_ROOT" "$OPENFL_NPM_REFERENCE" "$out/npm"
npm_api_status=0
node scripts/check-public-api.mjs "$OPENFL_NPM_REFERENCE" "$out/npm-public-api-diff.txt" --npm-artifact "$out/npm" || npm_api_status=$?
node scripts/npm/smoke.cjs "$out/npm"
OPENFL_FLIGHT_NPM="$out/npm" $browser_display bash test/harness/openfl-suite/gate-suite.sh flight-npm-esm "$out/openfl-suite-npm"
# One page loading the display, input and media runtimes: keyboard, a sound while the stage renders, and fullscreen all
# reach the one copy of Flight's host state the page has
$browser_display node test/npm-shared-host/run.mjs "$FLIGHT_HX_ROOT" "$out/npm" "$out/npm-shared-host"
# The same package loaded by the browser with no bundler: it must load and render; the module request count and the time
# to the first frame it prints are information
$browser_display node test/npm-native-esm/run.mjs "$out/npm" 1
# The SWC and the AS3 acceptance checks compile with Apache Royale, which needs Java
if [ -n "${ROYALE_HOME:-}" ]; then
node scripts/npm/build-swc.mjs "$out/npm"
$browser_display node scripts/npm/check-royale.mjs "$out/npm"
$browser_display node scripts/npm/check-as3-samples.mjs "$OPENFL_AS3_SAMPLES" "$OPENFL_AS3_GENERATOR" "$out/npm" "$out/required-as3" \
  demos/BunnyMark demos/HerokuShaders demos/NyanCat demos/PiratePig \
  features/display/AddingAnimation features/display/DisplayingABitmap features/display/DrawingShapes \
  features/display/CustomRendering features/display3D/HelloTriangle features/display3D/Stage3DCamera features/display3D/Stage3DMipmap \
  features/display/SimpleTilemap features/display/UsingBitmapData features/display/UsingSWFAssets \
  features/events/CreatingAMainLoop features/events/CreatingCustomEvents \
  features/events/HandlingKeyboardEvents features/events/HandlingMouseEvents \
  features/media/PlayingSound features/media/PlayingVideo features/text/AddingText generator-openfl/as3
else
  echo "SKIP openfl.swc, Royale and the AS3 samples: set ROYALE_HOME (and JAVA_HOME, OPENFL_AS3_SAMPLES, OPENFL_AS3_GENERATOR)"
fi
if [ "$api_status" -ne 0 ]; then exit "$api_status"; fi
if [ "$lime_api_status" -ne 0 ]; then exit "$lime_api_status"; fi
exit "$npm_api_status"
