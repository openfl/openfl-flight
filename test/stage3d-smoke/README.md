# Stage3D triangle probe

The probe assembles a vertex and fragment shader with AGALMiniAssembler,
uploads interleaved vertices and 16-bit indices, and runs Context3D.drawTriangles.
It reads a red pixel inside the triangle and a black pixel outside it.
It then samples a BitmapData texture, a ByteArray rectangle texture and a
typed-array cube texture through AGAL sampler slot 3.
It also draws into a texture with depth and stencil storage, samples that
texture, and reads the back buffer into an offset BitmapData region.
With S3TC available, it samples a block-compressed 2D texture and cube map
from ATF data.
It finishes with a GLSL shader that checks active binding lookup and repeated
source uploads.

Use Haxe 4.3.7 and the pinned Flight web package. The triangle probe obtains
WebGL directly from the canvas.
The Flight 0.6 ESM probe checks the multisampled render targets independently
of Stage and the display list.

## Browser WebGL

Start in the repository root and run the WebGL probe.

```sh
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" \
  test/harness/probes Stage3DTriangleProbe build/test/stage3d-triangle
node test/flight-app/check-web.mjs build/test/stage3d-triangle --stage3d-triangle
```

The browser reports `data-result="pass"` on the body.

## Flight 0.6 ESM back buffers

Use the pinned Flight ESM package with the application build runner.

```sh
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" \
  test/harness/probes Stage3DBufferProbe build/test/stage3d-esm-buffers
node test/flight-app/check-web.mjs build/test/stage3d-esm-buffers --stage3d-buffers
```

The browser reports `data-stage3d-buffers="pass"` after checking multisample
readback, the front buffer's lifetime between swaps, layer orientation, and
composition between the Stage background and the Flight 2D display list.

## DOM restoration and browser zoom

Chromium DevTools polls for the restored frame and zoom markers against a
wall-clock deadline. The zoom probe checks layer placement and back-buffer
dimensions at device pixel ratios 1 and 2.

```sh
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" \
  test/harness/probes Stage3DDomProbe build/test/stage3d-dom '' test/flight-app/lime-native-gl.hxml
node test/flight-app/check-web.mjs build/test/stage3d-dom --stage3d-dom
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" \
  test/harness/probes Stage3DZoomProbe build/test/stage3d-zoom
node test/flight-app/check-web.mjs build/test/stage3d-zoom --stage3d-zoom
node test/flight-app/check-web.mjs build/test/stage3d-zoom --stage3d-zoom-hidpi
```

## Flight desktop SDL GL host

The probe opens the default SDL GL window through the shared Flight desktop
host. It pumps the window, draws the 2D display list after the Stage3D hook,
reads pixels, presents, and closes on HashLink and hxcpp. Use the desktop
package and HashLink runtime from the Lime-free app gate.

```sh
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" \
  test/display-smoke/src Stage3DSdlHostProbe build/test/stage3d-sdl/hl
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" \
  test/display-smoke/src Stage3DSdlHostProbe build/test/stage3d-sdl/cpp
sdl_storage=$(mktemp -d)
LD_LIBRARY_PATH="$PWD/build/test/stage3d-sdl/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
  xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" build/test/stage3d-sdl/hl/app.hl "$sdl_storage"
xvfb-run -a build/test/stage3d-sdl/cpp/Stage3DSdlHostProbe "$sdl_storage"
```

## Flight desktop Stage3D resource uploads

The resource probe exercises indexed upload offsets, typed subviews, rectangle
textures, sampler state, generated mipmaps, asynchronous BC1 cube uploads, and
disposal. Build it with the desktop Flight SDK and the Winit Stage3D preview
enabled. Set `FLIGHT_HL_RUNTIME` when HashLink is outside `PATH`.

```sh
out="$PWD/build/test/stage3d-resources"
mkdir -p "$out"
printf '%s\n' '-D openfl_flight_stage3d_wgpu_preview' > "$out/preview.hxml"
node lime/tools/flight/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" \
  test/display-smoke/src NativeStage3DWgpuResourcesProbe "$out/hl" '' "$out/preview.hxml"
node lime/tools/flight/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" \
  test/display-smoke/src NativeStage3DWgpuResourcesProbe "$out/cpp" '' "$out/preview.hxml"
mkdir -p "$out/hl/winit" "$out/cpp/winit"
OPENFL_FLIGHT_TEST_BACKEND=winit LD_LIBRARY_PATH="$out/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
  xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" "$out/hl/app.hl" "$out/hl/winit"
OPENFL_FLIGHT_TEST_BACKEND=winit xvfb-run -a "$out/cpp/NativeStage3DWgpuResourcesProbe" "$out/cpp/winit"
cmp "$out/hl/winit/resources.rgba" "$out/cpp/winit/resources.rgba"
```

Each run writes its sampled pixel bytes to `resources.rgba`. For SDL GLX, set
`OPENFL_FLIGHT_TEST_BACKEND=sdl` and provide a separate output directory. For
SDL EGL, also set `SDL_VIDEO_FORCE_EGL=1`.

## Render targets and pipeline state

Build `Stage3DPipelineStateProbe` from `test/harness/probes` using the same
desktop commands and preview flag. It writes the exact RGBA samples to
`pipeline.rgba` and reports the partial edge coverage from its multisample
test. Compare the output across Winit, SDL GLX, and SDL EGL. Run the same
fixture against Chromium with the Flight web package.

```sh
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" \
  test/harness/probes Stage3DPipelineStateProbe build/test/stage3d-pipeline
node test/flight-app/check-web.mjs build/test/stage3d-pipeline --stage3d-pipeline
```

## Optional Lime desktop GL

Start in the repository root with hxcpp installed.

```sh
(cd test/stage3d-smoke && haxelib run lime build linux -debug -Dflight=0.4.0)
(cd build/stage3d-smoke/linux/bin && xvfb-run -a ./Stage3DTriangleProbe)
```

The native process prints `AGAL Context3D triangle rendered` and exits zero.

## Optional Lime Stage3D presentation

Register this checkout as `openfl` in the isolated registry. Build the
presentation probe through the standard OpenFL application entry point.

```sh
haxelib dev openfl "$PWD/openfl"
haxelib dev lime "$PWD/lime"
(cd test/stage3d-smoke && haxelib run lime build composition.xml html5 -debug)
node test/display-smoke/check-browser.mjs \
  "file://$PWD/build/stage3d-composition/html5/bin/index.html" --stage3d
```

The probe checks a multisampled back-buffer readback, layer position and
orientation, display list order, buffer swaps, and visibility. The browser reports
`data-stage3d-composition="pass"` on the body.

The same probe runs on the native Lime window.

```sh
(cd test/stage3d-smoke && haxelib run lime build composition.xml linux -debug -Dflight=0.4.0)
(cd build/stage3d-composition/linux/bin && xvfb-run -a ./Stage3DCompositionProbe)
```

The native process prints `Stage3D presented behind the display list` and
exits zero.

## HTML5 VideoTexture

The probe makes a local canvas video stream and samples two successive frames
through an AGAL shader. It checks deferred readiness when a second texture
attaches to the already-ready stream and verifies that detaching clears the
sampled texture while preserving the stream source and the last dimensions.

```sh
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/harness/probes \
  Stage3DVideoTextureProbe build/test/stage3d-video
node test/flight-app/check-web.mjs build/test/stage3d-video --stage3d-video
```
