# Flight re-pin verification for f2c547ed

Review superseded cdc3934c with f2c547ed to include HashLink format module packaging and third-party notices. I replayed the 21 delivered commits and independently applied the delivered aggregate diff to the same seed. The resulting Git trees were identical. The replay commit ID reflects local committer metadata. See the [tested tree](tested-tree.txt).

The two dependency commits were fetched by exact SHA from the approved GitHub repositories. Both tree IDs match the submitted provenance. Cargo inputs were populated with `cargo fetch --locked` before starting the fresh SDK build with networking disabled in Cargo. See the [source pins](pins.tsv) and [Cargo fetch](logs/cargo-fetch.log).

The earlier [0a9cb9eb verification](../proof-0a9cb9eb/summary.md) recorded one failed method on both Lime regression runtimes, `ui.WindowOrderTest.testWindowsAreStackedAsAsked`, and skips caused by the local Xvfb setup. The text suite then needed a separately built HashLink format module. The new gate and text replay use the candidate's own packaged module.

## Desktop SDK and source patches

The fresh Linux64 desktop SDK built offline with stock Stage3D enabled and exit 0. The independent source checker exited 0 and printed four PASS lines for the web pointer, Flight canvas, SDL drop events, and bindgen pointer patches. The first patch-check launch rejected the local dependency symlink as an untracked entry. I excluded that symlink from the checkout's local Git status and reran the unchanged checker. See the [SDK log](logs/sdk-build.log), [SDK artifact manifest](sdk-Linux64.json), and [patch-check log](logs/source-patches-launch.log).


## Web gate

All 61 web commands (full-gate steps 5–65) passed. The three probes that Builder saw fail to acquire WebGL2 all completed locally. [DOM Stage3D](gate-steps/058-L066.log) verified a restored frame after resize. The zoom checks passed at [DPR 1](gate-steps/060-L068.log) and [DPR 2](gate-steps/061-L069.log).

The [Lime832Compile build](gate-steps/077-L093.log) passed in the default 8.3.2 mode. The [HashLinkFormatSmoke build](gate-steps/078-L095.log) and its [run with an isolated HashLink executable](gate-steps/079-L100.log) both exited 0. See the [packaged module hash](format-smoke-sha256.txt).

Review reported that rebasing f2c547ed changed its head to c798f6d2. The two delivered aggregate diffs were byte-identical. The matrix continued on the verified replay tree.

## Full gate

The instrumented gate recorded 230 passing commands and one failure on the first run. Its wrapper exited 0 after completing the later checks. Step 143, the Winit HashLink pointer smoke, stopped in xdotool with `Error: Can't open display: (null)`. A serial replay of the same app and driver in a fresh Xvfb exited 0 and reported successful resize, motion, press, release, and wheel checks. The original 0a9cb9eb gate did not record this X11 failure. See the [complete command table](gate-steps.tsv), [initial failure](gate-steps/143-L183.log), and [isolated replay](logs/pointer-winit-hl-retry.log).

The npm build, public API comparison, smoke test, SWC, Royale and standard AS3 all passed. The standard AS3 selection passed 22/22. See [standard AS3 output](gate-steps/231-L290.log).

## Expanded npm and AS3

The expanded packaging checks passed the npm public API audit, smoke, Stage3D, both Royale checks and offline pack. They used the npm package and SWC from the gate. The expanded AS3 run passed 23/23, with Starling 2.8 reaching its main menu. The reference package passed 17/23. See the [serial packaging results](logs/npm-launch.log) and [expanded AS3 output](logs/as3-starling.log). The gate output was cleared before the first Flixel lane.

## Flixel HTML5 catalogs

The two quiet catalogs ran serially. Each reference passed 43/43 demos. In both the stock OpenFL with lime-flight lane and the OpenFL Flight lane, all 43 candidate builds failed with `LimeWindowBackend.hx:40: characters 61-75 : Type not found : WindowDragDrop`. No artwork comparisons ran. The 8.3.2 HTML5 canvas getter references a class guarded for Lime 8.4. The previous [55de74cd verification](../proof-55de74cd/summary.md) completed 42 artwork matches and one known divergence per lane. Review identified a fix in 86ea39d1 and asked for a separate retest there after this matrix.

See the [catalog totals](flixel-summary.tsv), [stock OpenFL results](flixel-stock-openfl.tsv), [OpenFL Flight results](flixel-openfl-flight.tsv), and [full first build failure](flixel-failures/stock-openfl/candidate/SplitScreen/gate-build.log).

## NativeWindow, Stage3D resources, bitmap mask and display

NativeWindow passed 4/4 on each combination of SDL or Winit with HashLink or hxcpp. The Stage3D resource probe passed all four lanes, including uploads, independent samplers, mipmaps, cube ATF, and disposal. The bitmap-mask capture passed on web, HashLink and hxcpp. The display comparator passed 30/30 scenarios on each native runtime, using the full desktop harness through its Flight application entry point. See the [serial native results](logs/native-launch.log), [HashLink display comparison](logs/display-hl.log), and [hxcpp display comparison](logs/display-cpp.log).

## Scale9 fixtures

All 20 pixel comparisons passed. Each of triangle overlap, gradient stroke, bitmap stroke, shader fill, and shader quad passed on SDL and Winit with both HashLink and hxcpp. See the [serial fixture results](logs/scale9-launch.log).

## Lime regressions

On the 23-class selector from the 55de74cd baseline, HashLink and hxcpp each recorded 217 method passes, zero failures, and eight environment skips. The raw totals were 571/571 and 572/572 assertions. Two OpenGL fallback cases in the earlier baseline are now excluded by the candidate's applicability list. Their injected SDL failure hook applies to stock Lime's own window creation, and Flight handles window creation through its host.

On the 27-class selector, both runtimes recorded 240 method passes, zero failures, and 11 skips out of 251. HashLink passed 641/641 raw assertions and hxcpp 642/642. The two stacking assertions that failed in 0a9cb9eb passed on both runtimes. All four X11 compositor checks still trace the lack of xprop locally. The other skips concern multi-display, maximize and minimize events, and OpenGL context attributes. See the [normalized results](lime-summary.tsv) and [per-method diagnostics](lime-methods.tsv).

## Text and curl

Both text suites passed 1,161 raw assertions, with 164 methods passing and one Japanese fallback method skipped on each runtime. As on 0a9cb9eb, both logs say the installed DejaVu Sans lacked an italic face. HashLink ran from an isolated runtime directory after removing format-module providers from its search path. The `fmt.hdll` copied beside the test binary has the same hash as [the gate's packaged module](format-smoke-sha256.txt). See the [HashLink run](logs/lime-text-hl-run.log) and [hxcpp run](logs/lime-text-cpp-run.log).

Proxy-free curl passed on HashLink with 49 methods passing, three skips, and 315 successful assertions. hxcpp had 46 methods passing, three skips, and one failing method after the two existing stock-failing exclusions. The initial hxcpp run and isolated replay both failed at line 113 in `net.CURLTest.testCollectingWhileHandlesAreMadeOnAnotherThread`, with `the other thread did not finish making handles`. The [earlier curl proof](../proof-f3c6acab/summary.md) passed this method. [Proof 0a9cb9eb](../proof-0a9cb9eb/summary.md) did not include a curl run. See the [original hxcpp output](logs/lime-curl-cpp-run.log) and [same-binary replay](logs/curl-cpp-replay.log).

## X11 mouse lock and drag

Mouse lock passed on all four SDL/Winit and HashLink/hxcpp combinations with `LC_ALL=C`. Under `C.UTF-8`, the SDL hxcpp app traced READY and LOCKED, while xdotool's name lookup returned no matching window and the driver exited 1. The SDL WM_NAME patch present in 0a9cb9eb allowed the same UTF-8 lookup to succeed. See the [UTF-8 trace](logs/mouse-cpp-sdl-utf8.log) and [serial probe results](logs/mouse-launch.log).

All four drag probes passed the repository's X11 driver, including text and files dropped in and a text drag out between two application windows. HashLink may report SIGTERM during the driver's normal teardown after the pass marker. See the [HashLink SDL trace](logs/drag-hl-sdl.log) and [hxcpp Winit trace](logs/drag-cpp-winit.log).
## Curl follow-up

Review classified this method as a known hxcpp GC-starvation flake and reported Builder reproduced it at earlier pins. Under the agreed three-run rule, the first two attempts failed and the third passed on the same binary. That run exited 0 with 311 successful assertions, three skips, and zero failures. The hxcpp curl matrix passes under that rule. See the [three exits](curl-cpp-attempts.tsv) and [passing third attempt](logs/curl-cpp-attempt-3.log).
