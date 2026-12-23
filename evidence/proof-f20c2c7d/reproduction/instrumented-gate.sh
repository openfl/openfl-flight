#!/usr/bin/env bash
set -u
quimby_step_number=0
quimby_step() {
    local quimby_line=$1 quimby_command=$2 quimby_status=0 quimby_log
    ((quimby_step_number+=1))
    printf -v quimby_log '%s/%03d-L%03d.log' "$GATE_STEP_LOGS" "$quimby_step_number" "$quimby_line"
    printf 'RUN %03d L%03d %s\n' "$quimby_step_number" "$quimby_line" "${quimby_command%%$'\n'*}"
    eval "$quimby_command" > "$quimby_log" 2>&1 || quimby_status=$?
    printf '%s\t%s\t%s\t%s\t%s\n' "$quimby_step_number" "$quimby_line" "$quimby_status" "${quimby_log##*/}" "${quimby_command//$'\n'/ }" >> "$GATE_STEP_TABLE"
    return "$quimby_status"
}

: "${FLIGHT_HX_ROOT:?Set FLIGHT_HX_ROOT to the prepared pinned Flight-hx checkout}"
: "${FLIGHT_WEB_PACKAGE:?Set FLIGHT_WEB_PACKAGE to the extracted Flight ESM package}"
: "${FLIGHT_DESKTOP_PACKAGE:?Set FLIGHT_DESKTOP_PACKAGE to the extracted Flight desktop package}"
: "${ROYALE_HOME:?Set ROYALE_HOME to the Apache Royale royale-asjs directory}"
: "${OPENFL_AS3_SAMPLES:?Set OPENFL_AS3_SAMPLES to the openfl-samples-as3 checkout}"
: "${OPENFL_AS3_GENERATOR:?Set OPENFL_AS3_GENERATOR to the generator-openfl checkout}"
: "${OPENFL_NPM_REFERENCE:?Set OPENFL_NPM_REFERENCE to the extracted openfl@9.5.2 package}"

cd "$GATE_PRODUCT" || exit $?
out="${FLIGHT_GATE_OUT:-$PWD/build/test/flight-app}"
api_status=0
quimby_step 15 'node scripts/check-public-api.mjs "$OPENFL_NPM_REFERENCE" "$out/public-api-diff.txt"' || api_status=$?
quimby_step 16 'node scripts/check-flight-source-patches.mjs "$FLIGHT_HX_ROOT"'
quimby_step 17 'node test/harness/native-dns-loopback.mjs "${HAXE_COMMAND:-haxe}" -cp openfl/src -cp test/harness/probes --run DnsResolverProbe'
quimby_step 18 'sh test/flight-app/check-haxelib-wrap.sh web "$out/consumer-wrap-web"'
quimby_step 19 'sh test/flight-app/check-haxelib-wrap.sh web-package "$out/consumer-wrap-package"'
quimby_step 20 'node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app BrowserFlightSmoke "$out/web" test/flight-app/assets'
quimby_step 21 'node test/flight-app/check-web.mjs "$out/web"'
quimby_step 22 'node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app AssetStartupProbe "$out/asset-startup" test/flight-app/asset-startup'
quimby_step 23 'node test/flight-app/check-web.mjs "$out/asset-startup" --asset-startup'
quimby_step 24 'node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/display-smoke/src FileReferenceTransferSmoke "$out/file-reference"'
quimby_step 25 'node test/display-smoke/file-reference-loopback.mjs browser "${CHROMIUM:-chromium}" "$out/file-reference/app.mjs"'
quimby_step 26 'node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/harness/probes URLLoaderCancellationProbe "$out/url-loader"'
quimby_step 27 'node test/harness/native-http-host.mjs --browser "${CHROMIUM:-chromium}" "$out/url-loader/app.mjs"'
quimby_step 28 'node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/harness/probes WebXMLSocketProbe "$out/xml-socket"'
quimby_step 29 'node test/harness/web-xml-socket.mjs --browser "${CHROMIUM:-chromium}" "$out/xml-socket/app.mjs"'
quimby_step 30 'node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/harness/probes WebSoundSamplesProbe "$out/web-sound-samples"'
quimby_step 31 'node test/harness/web-sound-capture.mjs "$out/web-sound-samples/app.mjs"'
quimby_step 32 'node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app PublicTextWebSmoke "$out/public-text" openfl/assets/fonts'
quimby_step 33 'node test/flight-app/check-web.mjs "$out/public-text" --public-text'
quimby_step 34 'node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/display-smoke/src BrowserEmbeddedFontSmoke "$out/embedded-font" openfl/assets/fonts'
quimby_step 35 'node test/flight-app/check-web.mjs "$out/embedded-font" --embedded-font'
quimby_step 36 'node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app PublicStageWebSmoke "$out/public-stage"'
quimby_step 37 'node test/flight-app/check-web.mjs "$out/public-stage" --public-stage'
quimby_step 38 'node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app PublicStageTouchProbe "$out/public-stage-touch"'
quimby_step 39 'node test/flight-app/check-web.mjs "$out/public-stage-touch" --public-stage-touch'
quimby_step 40 'node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app PublicBrowserStageContactProbe "$out/public-stage-contact"'
quimby_step 41 'node test/flight-app/check-web.mjs "$out/public-stage-contact" --public-stage-contact'
quimby_step 42 'node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app PublicStageFullscreenWebSmoke "$out/public-stage-fullscreen"'
quimby_step 43 'node test/flight-app/check-web.mjs "$out/public-stage-fullscreen" --public-stage-fullscreen'
quimby_step 44 'node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app PublicClipboardProbe "$out/public-clipboard"'
quimby_step 45 'node test/flight-app/check-web.mjs "$out/public-clipboard" --public-clipboard'
quimby_step 46 'node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app PublicRenderEventWebSmoke "$out/public-render-event"'
quimby_step 47 'node test/flight-app/check-web.mjs "$out/public-render-event" --public-render-event'
quimby_step 48 'node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/display-smoke/src NativeCachedRenderEventProbe "$out/cached-render-event"'
quimby_step 49 'node test/flight-app/check-web.mjs "$out/cached-render-event" --cached-render-event'
quimby_step 50 'node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/display-smoke/src StaticTextDisplayProbe "$out/static-text-display"'
quimby_step 51 'node test/flight-app/check-web.mjs "$out/static-text-display" --public-render-event'
for sample in PublicAlternateRenderEventWebSmoke PublicDomRenderEventWebSmoke PublicRenderEligibilityWebSmoke PublicStageAppearanceWebSmoke NestedBitmapCacheWebSmoke; do
quimby_step 53 'node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app "$sample" "$out/$sample"'
quimby_step 54 'node test/flight-app/check-web.mjs "$out/$sample" --public-render-event'
done
quimby_step 56 'node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app PublicStageSamplingWebSmoke "$out/PublicStageSamplingWebSmoke" openfl/assets/fonts'
quimby_step 57 'node test/flight-app/check-web.mjs "$out/PublicStageSamplingWebSmoke" --public-render-event'
quimby_step 58 'node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/harness/probes Stage3DBufferProbe "$out/stage3d-web"'
quimby_step 59 'node test/flight-app/check-web.mjs "$out/stage3d-web" --stage3d-buffers'
quimby_step 60 'node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/harness/probes Stage3DPipelineStateProbe "$out/stage3d-pipeline"'
quimby_step 61 'node test/flight-app/check-web.mjs "$out/stage3d-pipeline" --stage3d-pipeline'
quimby_step 62 'node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/harness/probes Stage3DCompositionProbe "$out/stage3d-composition"'
quimby_step 63 'node test/flight-app/check-web.mjs "$out/stage3d-composition" --stage3d'
quimby_step 64 'node test/flight-app/check-web.mjs "$out/stage3d-composition" --stage3d-hidpi'
quimby_step 65 'node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/harness/probes Stage3DDomProbe "$out/stage3d-dom" '"'"''"'"' test/flight-app/lime-native-gl.hxml'
quimby_step 66 'node test/flight-app/check-web.mjs "$out/stage3d-dom" --stage3d-dom'
quimby_step 67 'node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/harness/probes Stage3DZoomProbe "$out/stage3d-zoom"'
quimby_step 68 'node test/flight-app/check-web.mjs "$out/stage3d-zoom" --stage3d-zoom'
quimby_step 69 'node test/flight-app/check-web.mjs "$out/stage3d-zoom" --stage3d-zoom-hidpi'
quimby_step 70 'node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/harness/probes Stage3DVideoTextureProbe "$out/stage3d-video"'
quimby_step 71 'node test/flight-app/check-web.mjs "$out/stage3d-video" --stage3d-video'
quimby_step 72 'node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/harness/probes WebVideoAttachmentProbe "$out/video-attachment"'
quimby_step 73 'node test/harness/web-video-attachment.mjs "$out/video-attachment/app.mjs"'
# SDL GL is the default desktop gate. Winit remains a separate smoke of the same Flight package.
unset WAYLAND_DISPLAY WAYLAND_SOCKET
sdk_exit="$GATE_PRODUCT/../logs/sdk.exit"
while [[ ! -s "$sdk_exit" ]]; do sleep 10; done
[[ "$(cat "$sdk_exit")" == 0 ]] || exit 1
quimby_step 76 'sh test/flight-app/check-haxelib-wrap.sh native "$out/consumer-wrap-native"'
quimby_step 77 'node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src Stage3DSdlHostProbe "$out/stage3d-sdl/hl"'
quimby_step 78 'node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src Stage3DSdlHostProbe "$out/stage3d-sdl/cpp"'
sdl_storage=$(mktemp -d)
trap 'rm -rf "$sdl_storage"' EXIT
quimby_step 81 'LD_LIBRARY_PATH="$out/stage3d-sdl/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"  xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/stage3d-sdl/hl/app.hl" "$sdl_storage"'
quimby_step 83 'xvfb-run -a "$out/stage3d-sdl/cpp/Stage3DSdlHostProbe" "$sdl_storage"'
quimby_step 84 'node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeStage3DCommandsSmoke "$out/stage3d-native/hl"'
quimby_step 85 'node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeStage3DCommandsSmoke "$out/stage3d-native/cpp"'
quimby_step 86 'LD_LIBRARY_PATH="$out/stage3d-native/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"  xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/stage3d-native/hl/app.hl" "$sdl_storage"'
quimby_step 88 'xvfb-run -a "$out/stage3d-native/cpp/NativeStage3DCommandsSmoke" "$sdl_storage"'
quimby_step 89 'SDL_VIDEO_FORCE_EGL=1 LD_LIBRARY_PATH="$out/stage3d-native/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"  xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/stage3d-native/hl/app.hl" "$sdl_storage"'
quimby_step 91 'SDL_VIDEO_FORCE_EGL=1 xvfb-run -a "$out/stage3d-native/cpp/NativeStage3DCommandsSmoke" "$sdl_storage"'
# Every lime-flight class in its default Lime 8.3.2 mode, with no lime version define
quimby_step 93 'node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/flight-app Lime832Compile "$out/lime-8.3.2-api" "" test/flight-app/lime-8.3.2-api.hxml'
# The same in the browser, with the HTML5 backend and without the native one, in Lime 8.3.2 mode and in Lime 8.4 mode,
# each also as lime-flight's tools build it under stock OpenFL (lime-stock-openfl), whose code paths only that lane has
for mode in 8.3.2:Lime832Compile 8.4:Lime84Compile; do
  for lane in "" -stock; do
quimby_step 98 'node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app "${mode#*:}" "$out/lime-${mode%%:*}-api-web$lane" "" "test/flight-app/lime-${mode%%:*}-api-web$lane.hxml"'
  done
done
# HashLink's fmt library built from source beside an application that binds it, run on a HashLink with none
quimby_step 102 'node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/flight-app HashLinkFormatSmoke "$out/hashlink-fmt"'
hl_binary=$(command -v "${FLIGHT_HL_RUNTIME:-hl}")
bare_hl=$(mktemp -d)
cp "$hl_binary" "$bare_hl/hl"
for library in "$(dirname "$hl_binary")"/libhl.*; do if [ -e "$library" ]; then cp "$library" "$bare_hl/"; fi; done
quimby_step 107 'LD_LIBRARY_PATH="$out/hashlink-fmt:$bare_hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" "$bare_hl/hl" "$out/hashlink-fmt/app.hl"'
rm -rf "$bare_hl"
quimby_step 109 'node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/flight-app LimeNativeGLSmoke "$out/lime-native-gl/hl" "" test/flight-app/lime-native-gl.hxml'
quimby_step 110 'node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/flight-app LimeNativeGLSmoke "$out/lime-native-gl/cpp" "" test/flight-app/lime-native-gl.hxml'
for force_egl in 0 1; do
quimby_step 112 'SDL_VIDEO_FORCE_EGL="$force_egl" LD_LIBRARY_PATH="$out/lime-native-gl/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"  xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/lime-native-gl/hl/app.hl" "$sdl_storage"'
quimby_step 114 'SDL_VIDEO_FORCE_EGL="$force_egl" xvfb-run -a "$out/lime-native-gl/cpp/LimeNativeGLSmoke" "$sdl_storage"'
done
# lime-flight's render context loss and restore through Lime's public listeners, with the loss forced through the host
quimby_step 117 'node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/flight-app LimeContextLossSmoke "$out/lime-context-loss/hl" "" test/flight-app/lime-context-loss.hxml'
quimby_step 118 'node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/flight-app LimeContextLossSmoke "$out/lime-context-loss/cpp" "" test/flight-app/lime-context-loss.hxml'
quimby_step 119 'OPENFL_FLIGHT_TEST_BACKEND=sdl LD_LIBRARY_PATH="$out/lime-context-loss/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"  xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/lime-context-loss/hl/app.hl"'
quimby_step 121 'OPENFL_FLIGHT_TEST_BACKEND=sdl xvfb-run -a "$out/lime-context-loss/cpp/LimeContextLossSmoke"'
quimby_step 122 'node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeTileRenderingSmoke "$out/tile-rendering/hl"'
quimby_step 123 'node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeTileRenderingSmoke "$out/tile-rendering/cpp"'
for backend in sdl winit; do
quimby_step 125 'OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/tile-rendering/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"  xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/tile-rendering/hl/app.hl" "$sdl_storage"'
quimby_step 127 'OPENFL_FLIGHT_TEST_BACKEND="$backend" xvfb-run -a "$out/tile-rendering/cpp/NativeTileRenderingSmoke" "$sdl_storage"'
done
quimby_step 129 'OPENFL_FLIGHT_TEST_BACKEND=sdl SDL_VIDEO_FORCE_EGL=1 LD_LIBRARY_PATH="$out/tile-rendering/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"  xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/tile-rendering/hl/app.hl" "$sdl_storage"'
quimby_step 131 'OPENFL_FLIGHT_TEST_BACKEND=sdl SDL_VIDEO_FORCE_EGL=1 xvfb-run -a "$out/tile-rendering/cpp/NativeTileRenderingSmoke" "$sdl_storage"'
quimby_step 132 'node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/flight-app NativeGraphicsConsumptionProbe "$out/graphics-consumption/hl"'
quimby_step 133 'node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/flight-app NativeGraphicsConsumptionProbe "$out/graphics-consumption/cpp"'
for backend in sdl winit; do
quimby_step 135 'OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/graphics-consumption/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"  xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/graphics-consumption/hl/app.hl" "$sdl_storage"'
quimby_step 137 'OPENFL_FLIGHT_TEST_BACKEND="$backend" xvfb-run -a "$out/graphics-consumption/cpp/NativeGraphicsConsumptionProbe" "$sdl_storage"'
done
quimby_step 139 'node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeImageCodecSmoke "$out/image-codecs/hl"'
quimby_step 140 'node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeImageCodecSmoke "$out/image-codecs/cpp"'
quimby_step 141 'LD_LIBRARY_PATH="$out/image-codecs/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"  "${FLIGHT_HL_RUNTIME:-hl}" "$out/image-codecs/hl/app.hl" "$sdl_storage"'
quimby_step 143 '"$out/image-codecs/cpp/NativeImageCodecSmoke" "$sdl_storage"'
quimby_step 144 'node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/flight-app AssetStartupProbe "$out/asset-startup-native/hl"'
quimby_step 145 'node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/flight-app AssetStartupProbe "$out/asset-startup-native/cpp"'
asset_fixtures="$PWD/test/flight-app/asset-startup"
quimby_step 147 'LD_LIBRARY_PATH="$out/asset-startup-native/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"  "${FLIGHT_HL_RUNTIME:-hl}" "$out/asset-startup-native/hl/app.hl" "$asset_fixtures" "$PWD/openfl/assets/openfl.png"'
quimby_step 149 '"$out/asset-startup-native/cpp/AssetStartupProbe" "$asset_fixtures" "$PWD/openfl/assets/openfl.png"'
quimby_step 150 'node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeBitmapOperationsSmoke "$out/bitmap-operations/hl"'
quimby_step 151 'node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeBitmapOperationsSmoke "$out/bitmap-operations/cpp"'
quimby_step 152 'LD_LIBRARY_PATH="$out/bitmap-operations/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"  "${FLIGHT_HL_RUNTIME:-hl}" "$out/bitmap-operations/hl/app.hl"'
quimby_step 154 '"$out/bitmap-operations/cpp/NativeBitmapOperationsSmoke"'
# BitmapData.draw parity: the portable path (Node), native Cairo (HashLink, hxcpp) and Chromium follow Flash.
draw_out="$out/portable-draw"
quimby_step 157 'node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/display-smoke/src PortableDrawProbe "$draw_out/web"'
quimby_step 158 'node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src PortableDrawProbe "$draw_out/hl"'
quimby_step 159 'node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src PortableDrawProbe "$draw_out/cpp"'
quimby_step 160 '(cd "$draw_out/web" && node app.mjs) > "$draw_out/portable.txt"'
quimby_step 161 'node test/flight-app/check-web.mjs "$draw_out/web" --portable-draw "$draw_out/browser.txt"'
quimby_step 162 'LD_LIBRARY_PATH="$draw_out/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"  xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$draw_out/hl/app.hl" > "$draw_out/hl.txt"'
quimby_step 164 'xvfb-run -a "$draw_out/cpp/PortableDrawProbe" > "$draw_out/cpp.txt"'
quimby_step 165 'node test/display-smoke/check-portable-draw.mjs "$draw_out/portable.txt" "$draw_out/hl.txt" "$draw_out/browser.txt"'
quimby_step 166 'node test/display-smoke/check-portable-draw.mjs "$draw_out/portable.txt" "$draw_out/cpp.txt" "$draw_out/browser.txt"'
mask_out="$out/bitmap-mask-capture"
quimby_step 168 'node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/harness/probes BitmapMaskCaptureProbe "$mask_out/web"'
quimby_step 169 'node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes BitmapMaskCaptureProbe "$mask_out/hl"'
quimby_step 170 'node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes BitmapMaskCaptureProbe "$mask_out/cpp"'
quimby_step 171 'node test/flight-app/check-web.mjs "$mask_out/web" --bitmap-mask-capture'
quimby_step 172 'LD_LIBRARY_PATH="$mask_out/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"  xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$mask_out/hl/app.hl"'
quimby_step 174 'xvfb-run -a "$mask_out/cpp/BitmapMaskCaptureProbe"'

quimby_step 176 'node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeProcessSmoke "$out/native-process/hl"'
quimby_step 177 'node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeProcessSmoke "$out/native-process/cpp"'
quimby_step 178 'LD_LIBRARY_PATH="$out/native-process/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"  "${FLIGHT_HL_RUNTIME:-hl}" "$out/native-process/hl/app.hl" "$sdl_storage"'
quimby_step 180 '"$out/native-process/cpp/NativeProcessSmoke" "$sdl_storage"'

quimby_step 182 'node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeDisplayFrameSmoke "$out/hl"'
quimby_step 183 'node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeDisplayFrameSmoke "$out/cpp"'
quimby_step 184 'LD_LIBRARY_PATH="$out/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"  xvfb-run -a test/display-smoke/check-native.sh "${FLIGHT_HL_RUNTIME:-hl}" "$out/hl/app.hl"'
quimby_step 186 'xvfb-run -a test/display-smoke/check-native.sh "$out/cpp/NativeDisplayFrameSmoke"'
quimby_step 187 'node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeDesktopPointerSmoke "$out/pointer/hl"'
quimby_step 188 'node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src NativeDesktopPointerSmoke "$out/pointer/cpp"'
for backend in sdl winit; do
quimby_step 190 'OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/pointer/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"  xvfb-run -a test/display-smoke/check-native.sh "${FLIGHT_HL_RUNTIME:-hl}" "$out/pointer/hl/app.hl"'
quimby_step 192 'OPENFL_FLIGHT_TEST_BACKEND="$backend" xvfb-run -a test/display-smoke/check-native.sh "$out/pointer/cpp/NativeDesktopPointerSmoke"'
done
quimby_step 194 'node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/flight-app PublicDesktopStageProbe "$out/public-stage-native/hl"'
quimby_step 195 'node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/flight-app PublicDesktopStageProbe "$out/public-stage-native/cpp"'
for backend in sdl winit; do
quimby_step 197 'OPENFL_FLIGHT_TEST_PUBLIC_STAGE=1 OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/public-stage-native/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"  xvfb-run -a test/display-smoke/check-native.sh "${FLIGHT_HL_RUNTIME:-hl}" "$out/public-stage-native/hl/app.hl" "$PWD/openfl/assets/fonts/NotoSans-Regular.ttf"'
quimby_step 199 'OPENFL_FLIGHT_TEST_PUBLIC_STAGE=1 OPENFL_FLIGHT_TEST_BACKEND="$backend"  xvfb-run -a test/display-smoke/check-native.sh "$out/public-stage-native/cpp/PublicDesktopStageProbe" "$PWD/openfl/assets/fonts/NotoSans-Regular.ttf"'
done
quimby_step 202 'node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/flight-app PublicStageTouchProbe "$out/public-stage-touch-native/hl"'
quimby_step 203 'node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/flight-app PublicStageTouchProbe "$out/public-stage-touch-native/cpp"'
for backend in sdl winit; do
quimby_step 205 'OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/public-stage-touch-native/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"  xvfb-run -a test/display-smoke/check-public-stage-touch.sh "${FLIGHT_HL_RUNTIME:-hl}" "$out/public-stage-touch-native/hl/app.hl"'
quimby_step 207 'OPENFL_FLIGHT_TEST_BACKEND="$backend"  xvfb-run -a test/display-smoke/check-public-stage-touch.sh "$out/public-stage-touch-native/cpp/PublicStageTouchProbe"'
done
quimby_step 210 'node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/flight-app PublicStageFullscreenDesktopProbe "$out/public-fullscreen-native/hl"'
quimby_step 211 'node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/flight-app PublicStageFullscreenDesktopProbe "$out/public-fullscreen-native/cpp"'
fullscreen_wm="$out/public-fullscreen-native/x11-wm"
quimby_step 213 '${CC:-cc} -o "$fullscreen_wm" test/display-smoke/fullscreen-x11-wm.c -lX11'
for route in sdl winit sdl-egl; do
  backend=$route
  if [ "$route" = sdl-egl ]; then
    backend=sdl
    export SDL_VIDEO_FORCE_EGL=1
  fi
quimby_step 220 'OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/public-fullscreen-native/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"  xvfb-run -a sh test/display-smoke/check-fullscreen-x11.sh "$fullscreen_wm" "${FLIGHT_HL_RUNTIME:-hl}" "$out/public-fullscreen-native/hl/app.hl" "$sdl_storage"'
quimby_step 222 'OPENFL_FLIGHT_TEST_BACKEND="$backend"  xvfb-run -a sh test/display-smoke/check-fullscreen-x11.sh "$fullscreen_wm" "$out/public-fullscreen-native/cpp/PublicStageFullscreenDesktopProbe" "$sdl_storage"'
done
unset SDL_VIDEO_FORCE_EGL
quimby_step 226 'node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/flight-app PublicClipboardProbe "$out/public-clipboard-native/hl"'
quimby_step 227 'node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/flight-app PublicClipboardProbe "$out/public-clipboard-native/cpp"'
for backend in sdl winit; do
quimby_step 229 'OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/public-clipboard-native/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"  xvfb-run -a test/display-smoke/check-public-clipboard.sh "${FLIGHT_HL_RUNTIME:-hl}" "$out/public-clipboard-native/hl/app.hl"'
quimby_step 231 'OPENFL_FLIGHT_TEST_BACKEND="$backend"  xvfb-run -a test/display-smoke/check-public-clipboard.sh "$out/public-clipboard-native/cpp/PublicClipboardProbe"'
done
quimby_step 234 'node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/flight-app PublicDesktopTextProbe "$out/public-text-native/hl"'
quimby_step 235 'node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/flight-app PublicDesktopTextProbe "$out/public-text-native/cpp"'
quimby_step 236 'node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes NativeURLLoaderLoopback "$out/url-loader-native/hl"'
quimby_step 237 'node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes NativeURLLoaderLoopback "$out/url-loader-native/cpp"'
quimby_step 238 'node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes NativeURLLoaderWireProbe "$out/url-loader-wire/hl"'
quimby_step 239 'node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes NativeURLLoaderWireProbe "$out/url-loader-wire/cpp"'
quimby_step 240 'node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes NativeSocketLoopback "$out/socket-native/hl"'
quimby_step 241 'node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes NativeSocketLoopback "$out/socket-native/cpp"'
quimby_step 242 'node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes NativeDatagramSocketLoopback "$out/datagram-native/hl"'
quimby_step 243 'node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes NativeDatagramSocketLoopback "$out/datagram-native/cpp"'
quimby_step 244 'node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src FileReferenceTransferSmoke "$out/file-reference-native/hl"'
quimby_step 245 'node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/display-smoke/src FileReferenceTransferSmoke "$out/file-reference-native/cpp"'
quimby_step 246 'node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes NativeFileStreamProbe "$out/file-stream-native/hl"'
quimby_step 247 'node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes NativeFileStreamProbe "$out/file-stream-native/cpp"'
quimby_step 248 'node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes NativeSoundLoadingProbe "$out/sound-loading/hl"'
quimby_step 249 'node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes NativeSoundLoadingProbe "$out/sound-loading/cpp"'
quimby_step 250 'node host/scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes NativeSoundPlaybackProbe "$out/sound-playback/hl"'
quimby_step 251 'node host/scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" test/harness/probes NativeSoundPlaybackProbe "$out/sound-playback/cpp"'
font="$PWD/openfl/assets/fonts/NotoSerif-Regular.ttf"
for backend in sdl winit; do
quimby_step 254 'OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/public-text-native/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"  xvfb-run -a test/display-smoke/check-public-native-text.sh "$font" "${FLIGHT_HL_RUNTIME:-hl}" "$out/public-text-native/hl/app.hl"'
quimby_step 256 'OPENFL_FLIGHT_TEST_BACKEND="$backend"  xvfb-run -a test/display-smoke/check-public-native-text.sh "$font" "$out/public-text-native/cpp/PublicDesktopTextProbe"'
quimby_step 258 'OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/url-loader-native/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"  node test/harness/native-http-host.mjs xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/url-loader-native/hl/app.hl"'
quimby_step 260 'OPENFL_FLIGHT_TEST_BACKEND="$backend"  node test/harness/native-http-host.mjs xvfb-run -a "$out/url-loader-native/cpp/NativeURLLoaderLoopback"'
quimby_step 262 'OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/url-loader-wire/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"  xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/url-loader-wire/hl/app.hl" "$out/url-loader-wire"'
quimby_step 264 'OPENFL_FLIGHT_TEST_BACKEND="$backend"  xvfb-run -a "$out/url-loader-wire/cpp/NativeURLLoaderWireProbe" "$out/url-loader-wire"'
quimby_step 266 'OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/socket-native/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"  xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/socket-native/hl/app.hl" "$out/socket-native"'
quimby_step 268 'OPENFL_FLIGHT_TEST_BACKEND="$backend"  xvfb-run -a "$out/socket-native/cpp/NativeSocketLoopback" "$out/socket-native"'
quimby_step 270 'OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/datagram-native/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"  xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/datagram-native/hl/app.hl" "$out/datagram-native"'
quimby_step 272 'OPENFL_FLIGHT_TEST_BACKEND="$backend"  xvfb-run -a "$out/datagram-native/cpp/NativeDatagramSocketLoopback" "$out/datagram-native"'
quimby_step 274 'OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/file-reference-native/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"  node test/display-smoke/file-reference-loopback.mjs native xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/file-reference-native/hl/app.hl"'
quimby_step 276 'OPENFL_FLIGHT_TEST_BACKEND="$backend"  node test/display-smoke/file-reference-loopback.mjs native xvfb-run -a "$out/file-reference-native/cpp/FileReferenceTransferSmoke"'
quimby_step 278 'OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/file-stream-native/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"  xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/file-stream-native/hl/app.hl" "$out/file-stream-native"'
quimby_step 280 'OPENFL_FLIGHT_TEST_BACKEND="$backend"  xvfb-run -a "$out/file-stream-native/cpp/NativeFileStreamProbe" "$out/file-stream-native"'
quimby_step 282 'OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/sound-loading/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"  node test/harness/native-sound-loopback.mjs xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/sound-loading/hl/app.hl"'
quimby_step 284 'OPENFL_FLIGHT_TEST_BACKEND="$backend"  node test/harness/native-sound-loopback.mjs xvfb-run -a "$out/sound-loading/cpp/NativeSoundLoadingProbe"'
quimby_step 286 'OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$out/sound-playback/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"  node test/harness/native-sound-capture.mjs xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/sound-playback/hl/app.hl"'
quimby_step 288 'OPENFL_FLIGHT_TEST_BACKEND="$backend"  node test/harness/native-sound-capture.mjs xvfb-run -a "$out/sound-playback/cpp/NativeSoundPlaybackProbe"'
done
quimby_step 291 'node scripts/npm/build.mjs "$FLIGHT_HX_ROOT" "$OPENFL_NPM_REFERENCE" "$out/npm"'
npm_api_status=0
quimby_step 293 'node scripts/check-public-api.mjs "$OPENFL_NPM_REFERENCE" "$out/npm-public-api-diff.txt" --npm-artifact "$out/npm"' || npm_api_status=$?
quimby_step 294 'node scripts/npm/smoke.cjs "$out/npm"'
quimby_step 295 'node scripts/npm/build-swc.mjs "$out/npm"'
quimby_step 296 'node scripts/npm/check-royale.mjs "$out/npm"'
quimby_step 297 'node scripts/npm/check-as3-samples.mjs "$OPENFL_AS3_SAMPLES" "$OPENFL_AS3_GENERATOR" "$out/npm" "$out/required-as3"  demos/BunnyMark demos/HerokuShaders demos/NyanCat demos/PiratePig  features/display/AddingAnimation features/display/DisplayingABitmap features/display/DrawingShapes  features/display/CustomRendering features/display3D/HelloTriangle features/display3D/Stage3DCamera features/display3D/Stage3DMipmap  features/display/SimpleTilemap features/display/UsingBitmapData features/display/UsingSWFAssets  features/events/CreatingAMainLoop features/events/CreatingCustomEvents  features/events/HandlingKeyboardEvents features/events/HandlingMouseEvents  features/media/PlayingSound features/media/PlayingVideo features/text/AddingText generator-openfl/as3'
if [ "$api_status" -ne 0 ]; then exit "$api_status"; fi
exit "$npm_api_status"
