# Verification of review head b24d3b0a

Review superseded 586b9416 with b24d3b0a and added the frame-pacing tests. The fresh offline Flight desktop SDK build had already started on 586b9416 with Flight-hx a659a6e6 and stock Stage3D enabled. Both native source trees and the desktop build script matched the successor, so its verification used that fresh SDK. The successor's native toolkit cache began empty. See the [tested tree](tested-tree.txt) and [SDK build log](logs/rebuild.log).

## Focused Lime 8.4.0-rc.1 checks

Cairo and HarfBuzz passed 277/277 methods on each of HashLink and C++. FrameOptionsTest passed 4/4 on HashLink. FrameSwapCollectorTest reported a raw pass but was skipped because the environment had no window to draw to.

WindowOrderTest passed 3/4 on HashLink. Its only failure, `testWindowsAreStackedAsAsked`, also occurs with stock Lime on Xvfb. The original tally counted the utest reporter's raw pass results. The harness's environment-skip rule classifies the four WindowCompositorTest cases as skipped because xprop was unavailable. It also classifies three WindowFullscreenStateTest cases as skipped because Xvfb delivered no maximize or minimize event. Two fullscreen methods passed. See the [skip traces](lime-diagnostics.tsv).

The combined C++ Window project compiled. During its first WindowOrderTest case, the native overlay aborted in `openfl_desktop_window.rs:1341` at a Rust slice precondition check. No assertion result was emitted before the abort. See the [original runtime log](logs/unit-window-cpp-run.log).

## Static toolkit linkage

`ldd` and ELF dynamic entries show no system Cairo, FreeType, HarfBuzz, or pixman libraries for the HashLink `openfl_cairo.hdll` binding or the C++ Cairo test runner. `nm` found definitions of representative symbols for all four libraries in both artifacts. See [HashLink symbols](logs/link-hl-nm-defined.log), [C++ symbols](logs/link-cpp-nm-defined.log), [HashLink dependencies](logs/link-hl-ldd.log), and [C++ dependencies](logs/link-cpp-ldd.log).

The three isolated C++ Window projects also compiled and then aborted at the same overlay check before reporting a method result. The order diagnostic build excluded the first stacking case to check whether the remaining methods could report. It aborted in its first remaining case. See the [fullscreen log](logs/unit-fullscreen-cpp-run.log), [compositor log](logs/unit-compositor-cpp-run.log), and [remaining order log](logs/unit-order-cpp-run.log).

## Expanded HaxeFlixel Chromium catalogs

Both catalogs launched all 43 reference and candidate demos against real Lime 8.4.0-rc.1 with OpenFL 9.5.2. The stock-over-lime-flight lane finished with 42 artwork passes and one known divergence at 2.61%. The openfl-flight lane finished with 41 artwork passes, one known divergence at 3.15%, and one mismatch. Both known divergence rows were FlxSpriteFilters and stayed within their recorded bounds.

The openfl-flight BlendModeShaders comparison measured 81.59% changed pixels in the configured comparison crop. Both captures showed the same control labels, with different control-background and scene colors. The unchanged isolated replay passed with 0.00% changed pixels. The full-catalog exit remains 1. See the [stock table](stock-openfl-web.tsv), [openfl-flight table](openfl-flight-web.tsv), and [isolated replay result](openfl-flight-web-blend-shaders-control.json). Both sets of captures are preserved.

## Superseded gate

Review superseded this head with 23272dff before the full gate ran to completion. The first 105 completed commands passed. The C++ AssetStartupProbe build was in progress when the run stopped. See the [partial gate result](superseded-gate-steps.tsv).
