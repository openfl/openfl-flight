# Display smoke test

The HTML5 check builds the standard Haxe OpenFL application with Lime 8.3.2
and the legacy Flight `d08b491` haxelib. Use an isolated haxelib registry
with this repository registered as `openfl`. The version flag preserves
Flight's version through Lime's legacy presence define.

From the repository root:

```sh
(cd test/display-smoke && haxelib run lime build html5 -debug -Dflight=0.4.0)
python3 -m http.server 8765 --bind 127.0.0.1 --directory build/display-smoke/html5/bin
```

In another shell, run the probe with Node 22+ and Chromium on `PATH`:

```sh
node test/display-smoke/check-browser.mjs http://127.0.0.1:8765/index.html
```

Set `CHROMIUM` to select a Chromium executable. The probe checks one
composited pixel each from the Graphics rectangle, Bitmap and Stage
background. It sends browser mouse input through DevTools and checks that the
OpenFL listener receives the event with the expected target and coordinates.
