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

Use Haxe 4.3.7. The direct browser probe uses Flight-hx d08b491 in an
isolated haxelib registry and obtains WebGL directly from the canvas.
The Flight 0.6 ESM probe checks the multisampled render targets independently
of Stage and the display list.

## Browser WebGL

Start in the repository root and run the WebGL probe.

```sh
mkdir -p build/test/stage3d-triangle
haxe -cp src -cp test/harness/probes -lib flight \
  -D openfl -D html5 -main Stage3DTriangleProbe -dce full \
  -js build/test/stage3d-triangle/probe.js
printf '%s\n' '<!doctype html><body><script src="probe.js"></script></body>' \
  > build/test/stage3d-triangle/index.html
chromium --headless --use-gl=angle --use-angle=swiftshader \
  --enable-unsafe-swiftshader --dump-dom "file://$PWD/build/test/stage3d-triangle/index.html"
```

The browser reports `data-result="pass"` on the body.

## Flight 0.6 ESM back buffers

Use the pinned Flight ESM package with the application build runner.

```sh
node scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" \
  test/harness/probes Stage3DBufferProbe build/test/stage3d-esm-buffers
chromium --headless --allow-file-access-from-files --use-gl=angle \
  --use-angle=swiftshader --enable-unsafe-swiftshader --dump-dom \
  "file://$PWD/build/test/stage3d-esm-buffers/index.html"
```

The browser reports `data-stage3d-buffers="pass"` after checking multisample
readback, the front buffer's lifetime between swaps, layer orientation, and
composition between the Stage background and the Flight 2D display list.

## Flight desktop SDL GL host

The probe opens the default SDL GL window through the shared Flight desktop
host. It pumps the window, draws the 2D display list after the Stage3D hook,
reads pixels, presents, and closes on HashLink and hxcpp. Use the desktop
package and HashLink runtime from the Lime-free app gate.

```sh
node scripts/build-flight-app.mjs hl "$FLIGHT_DESKTOP_PACKAGE" \
  test/display-smoke/src Stage3DSdlHostProbe build/test/stage3d-sdl/hl
node scripts/build-flight-app.mjs cpp "$FLIGHT_DESKTOP_PACKAGE" \
  test/display-smoke/src Stage3DSdlHostProbe build/test/stage3d-sdl/cpp
sdl_storage=$(mktemp -d)
LD_LIBRARY_PATH="$PWD/build/test/stage3d-sdl/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
  xvfb-run -a "${FLIGHT_HL_RUNTIME:-hl}" build/test/stage3d-sdl/hl/app.hl "$sdl_storage"
xvfb-run -a build/test/stage3d-sdl/cpp/Stage3DSdlHostProbe "$sdl_storage"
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
haxelib dev openfl "$PWD"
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

The probe makes a local video stream from a canvas, samples two successive
frames through the AGAL shader, and checks that detaching clears the texture.

```sh
mkdir -p build/test/stage3d-video
haxe -cp src -cp test/harness/probes -lib flight \
  -D openfl -D html5 -main Stage3DVideoTextureProbe \
  -dce full -js build/test/stage3d-video/probe.js
printf '%s\n' '<!doctype html><body><script src="probe.js"></script></body>' \
  > build/test/stage3d-video/index.html
node test/display-smoke/check-browser.mjs \
  "file://$PWD/build/test/stage3d-video/index.html" --stage3d-video
```
