# Milestone verification of 8036493f

The 21 delivered commits were replayed from the parcel seed in a detached worktree. Their tree matches an independent application of the delivered aggregate diff. See [tree provenance](tested-tree.txt).

The Flight desktop SDK inputs match those verified at 6c5ebe6f. The milestone uses that SDK and builds the native toolkit from the replayed product tree. [Prior SDK verification](../proof-6c5ebe6f/summary.md)

Review rebased this milestone to 1267bacf. The two delivered aggregate diffs are byte-identical, so the matrix remains recorded against 8036493f.

## Embedded video and WebView

On HashLink and hxcpp, VideoBytesTest passed seven methods including the embedded-asset assertion that failed before this milestone. Nine decoder-dependent methods skipped per runtime because GStreamer is unavailable.

The native WebViewTest runs each passed the supported check and skipped 20 view cases with no WebKitGTK engine. Chromium passed both WebView methods. See the [method results](lime-methods.tsv).

## Harness retries

The compatibility hxcpp build twice hit an assembler error while creating object files in the compiler cache. The replay uses an isolated cache with precreated shard directories and automatic eviction disabled.

The first native Flixel launch picked up the integration HashLink library while loading a stock Lime executable built for its bundled HashLink. The rerun removes directories containing a competing libhl from the loader path, leaving the app's own runtime available through its executable runpath. The [original loader error](logs/flixel-linux-stock-hl-loader-original.log) is retained.

## Compatibility catalog

| Runtime | Passed | Failed | Blocked |
| --- | ---: | ---: | ---: |
| HashLink | 128 | 0 | 0 |
| hxcpp | 128 | 0 | 0 |
| Chromium | 108 | 0 | 20 |

The corrected hxcpp build and run passed on the same product tree. See the [replay log](logs/catalog-cpp-replay.log) and [browser results](catalog-browser.json).

The stock-OpenFL HTML5 run initially reported a CollisionAndGrouping capture timeout. The focused replay passed on both reference and candidate with 0.03% artwork difference. [Replay result](flixel-html5-stock-openfl-replay.json)

## Flixel browser controls

Every named demo passed runtime and artwork checks in both browser modes, and the stock reference passed all four during both runs. The differences below are the checked pixel fractions reported by the gate, expressed as percentages.

| Demo | Stock OpenFL over lime-flight | OpenFL Flight |
| --- | ---: | ---: |
| FlxBitmapText | 0.44% | 0.44% |
| MosaicEffect | 0.00% | 0.11% |
| BlendModeShaders | 0.00% | 0.00% |
| BlendModes | 0.45% | 0.45% |

The reported 7.20% BlendModes mismatch did not reproduce. The harness excludes the unscored parts of the image from the BlendModes and MosaicEffect comparisons. See the [control results](flixel-browser-controls.tsv) and full JSONs for the raw and checked differences.

## Window, Stage3D, mask and display

NativeWindow passed on SDL and Winit across HashLink and hxcpp. The native Stage3D resource probe passed in all four configurations, and the bitmap mask probe passed on HashLink, hxcpp and Chromium.

Both native display runs passed 30/30 scenarios. The original hxcpp display build failed at link time on a shared hxcpp runtime archive. The same build and test passed with a separate compiler cache. [Display replay log](logs/display-cpp-replay.log)

All 20 Scale9 runs passed, covering five fixtures across SDL and Winit on HashLink and hxcpp. [Scale9 logs](logs/scale9-launch.log)

## Lime regression and text

The 27-class regression had 240 passes, 11 skips and zero failed methods per native runtime. HashLink passed 641 assertions and hxcpp passed 642. Window stacking passed on both. The text suite passed 1,161 assertions per runtime, with one environment-dependent font method skipped per runtime. [Method results](lime-methods.tsv)

Curl passed on the first attempt in both proxy-free native lanes. HashLink recorded 49 passing methods, three skips, and 317 successful assertions. hxcpp recorded 47 passing methods, three skips, and 311 successful assertions with the existing two stock-failing exclusions. The handle-thread test passed on the first attempt, so the three-attempt rule did not require additional runs.

## X11 input

Mouse lock passed in all four native lanes with `LC_ALL=C`. The separate SDL hxcpp run with `C.UTF-8` reproduced the known xdotool window-name lookup miss. Drag passed on both backends and runtimes after replaying the initial SDL HashLink outbound-event failure. The first run recorded `REAL out 0`. The isolated replay produced `REAL out 1` with all expected events. [Drag replay](logs/drag-hl-sdl-replay.log)

## FrameLoop and storage

On both SDL HashLink and hxcpp, FrameLoopTest ran 40 methods with 33 passes, four known pacing failures and three skips. The failures were the two idle sleep profiles, idle resize delivery and the timer beside a shown window. The skips were the no-WebKitGTK case and two cases that require display-paced swaps. An additional Chromium selector found zero applicable FrameLoop methods. Chromium VideoBytes passed 3/3. [Method outcomes](lime-methods.tsv)

The legacy Lime suite passed 217 methods with eight skips on each native runtime. The supplemental storage checks reproduced the known root-volume assertion on the overlay root and the local no-keyring skips. [Environment and root mount](environment.txt)

## Flight-app gate, npm and AS3

All 235 instrumented gate commands passed. The gate's 65-command web section passed in full, including the Stage3D checks flagged for comparison. The standard AS3 run passed 22/22. [Gate command table](gate-steps.tsv)

All expanded npm checks passed, including public declarations, smoke, Stage3D, both Royale checks and the offline pack. Expanded AS3 passed 23/23 and Starling reached its main menu. The stock reference passed 17/23. [npm log](logs/npm-launch.log) [Expanded AS3 log](logs/as3-starling.log)

## Native Flixel

The completed HashLink sweeps passed all 43 demos under SDL and Winit in both modes. Each lane recorded 42 artwork matches and the documented FlxSpriteFilters divergence. The Linux stock-OpenFL compatibility mode uses the project harness's native OpenFL Flight frontend, while retaining real Lime and stock OpenFL as the reference. [Lane totals](flixel-summary.tsv)

## Full Flixel browser sweeps

Both modes reached 43/43 paired reference and candidate runtime passes after focused replays. Each recorded 42 artwork matches and one known FlxSpriteFilters divergence. The stock-OpenFL first sweep had a candidate capture timeout in CollisionAndGrouping, which passed its replay. The OpenFL Flight first sweep had a reference capture timeout in FlxPieDial, followed by a candidate capture timeout on its first replay. Both sides passed the second replay at 0.28% artwork difference. [Original browser lane totals](flixel-summary.tsv) [FlxPieDial passing replay](flixel-html5-openfl-flight-replay2.json)

## Completed native Flixel matrix

The final hxcpp results cover each of the 43 pinned demos exactly once per backend and mode across the two demo sets. All four hxcpp lanes recorded 43 reference and 43 candidate passes, plus 42 artwork matches and the single FlxSpriteFilters divergence per lane. The same totals hold across the four HashLink lanes. The paired browser lanes reach those totals after the focused replays documented above. [Verified matrix](logs/flixel-verified-matrix.log)

A redundant launcher briefly truncated the Linux stock-OpenFL console log before it was stopped. The original per-demo result JSON remained intact and supplied the counts. No product source was edited during verification.
