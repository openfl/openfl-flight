# Verification of 0a9cb9eb

Review superseded 744eb32f while its full gate was underway. I finished that gate before starting a fresh SDK build from the exact 0a9cb9eb commit, which adds the SDL transparent-window patch. See the [tested tree and patch hashes](tested-tree.txt).

The [text](text-selector.txt) and [27-class regression](regression-selector.txt) selectors came from the tested README. Review requested separate [WindowCompositorTest and WindowTest](window-selector.txt) results. This workspace lacks xprop. Review directed me to report the local skip traces and retain Builder's stated 71/71 run as separate evidence for the X11 property checks.

## SDK and patch verification

The new Linux64 desktop SDK rebuilt offline with stock Stage3D enabled and exit 0. The independent source patch check exited 0. It reported PASS for both `native/desktop-window/sdl-transparent-window.patch` and the `sdl3-src-wm-name.patch` crate patch against sdl3-src 3.4.22. See the [build log](logs/sdk-build.log), [SDK manifest](sdk-Linux64.json), and [source patch check](logs/source-patches-launch.log).

## Full gate

All 228 commands returned 0 and the wrapper exited 0. Steps 106–117 passed on the first run without the reported NativeToolkit mount-sync error. Clipboard step 165 and all six URLLoader wire commands passed. npm, SWC, Royale and standard AS3 acceptance (22/22) passed. See the [per-command results](gate-steps.tsv) and [AS3 acceptance log](gate-steps/228-L280.log). The gate output was cleared after preserving its logs.

## Lime unit regression

On each runtime the 27-class selector recorded 251 methods, with 239 passes, 11 skips, and one failure. Both runs failed the two assertions on line 175 of `ui.WindowOrderTest.testWindowsAreStackedAsAsked`, after `a.orderAbove(b)` and `b.orderBelow(a)`. HashLink recorded 639 passing assertions and hxcpp 640. The HashLink run began with WindowCompositorTest. Both runs recorded skips for four compositor property checks, three multi-display checks, three fullscreen event checks, and one OpenGL attributes check. See the [counts](lime-summary.tsv), [per-method results and skip traces](lime-methods.tsv), [HashLink log](logs/lime-regression-hl-run.log), and [hxcpp log](logs/lime-regression-cpp-run.log).

## Lime 8.3.2 font probes

Glyph lookup, HarfBuzz font and shaping, and Cairo font lifetime and UTF-8 text each built and ran with exit 0 on HashLink and hxcpp. Each run emitted its PASS marker. Cairo counted 67 glyph pixels and 66 text-path pixels. See [all exit codes](check-exits.tsv), the [glyph log](logs/LimeFontGlyphProbe-hl-run.log), the [HarfBuzz log](logs/LimeHarfBuzzFontProbe-hl-run.log), and the [Cairo log](logs/LimeCairoFontSmoke-hl-run.log).

## Separate WindowCompositorTest and WindowTest run

Both runtimes exited 0 with 70/70 raw assertions. Each recorded 16 method passes and four trace-confirmed skips for missing xprop. The runner prints those methods as passes in its structured output. The per-method table applies the repository comparator's trace-aware skip classification. The skipped cases were:

- `testEachOpaqueWindowAsksTheSame`
- `testAnOpaqueWindowAsksToBypassTheCompositorUnlessTheApplicationKeepsIt`
- `testAWindowAfterATransparentOneAsksAsAnOpaqueOne`
- `testATransparentWindowDoesNotAskToBypassTheCompositor`

The independent Builder run with xprop reported 71/71 assertions and zero skips. See the local [HashLink log](logs/lime-window-hl-run.log) and [hxcpp log](logs/lime-window-cpp-run.log).

## Native mouse lock

SDL and Winit passed on HashLink and hxcpp. Each probe exited 0 and emitted the relative-motion PASS marker. The driver found the visible window by name with xdotool. The separate SDL hxcpp run under `LC_ALL=C.UTF-8` traced window discovery, focus, and `xdotool click 1`, then passed the motion assertions. See the [UTF-8 trace](logs/mouse-cpp-sdl-utf8-click.log) and [individual exit codes](check-exits.tsv).

The mouse wrapper emitted a syntax error after all individual lanes had completed because I edited the wrapper while it was running. The individual lane logs and exits were already written. The later click run used the built hxcpp executable through a separate wrapper.

## Nine-class Lime text suite

HashLink and hxcpp each exited 0 with 1,161/1,161 raw assertions, 164 passing methods, and one trace-confirmed skip for missing Japanese font coverage. Both logs say DejaVu Sans lacks an installed italic face, so the test received its regular face. Builder reported 1,167 passing assertions on its font set.

The first HashLink launch stopped before running tests because the local runtime lacked `fmt.hdll`. I built the standard module from the existing HashLink checkout at 03110f7 and retried the same test binary with the module on its library path. The first module build exposed Linux word-size and Ogg typedef configuration gaps in the vendored sources. The retry supplied the compiler's word size and enabled the existing portable typedefs in a scratch copy of the Ogg headers. See the [initial loader error](logs/lime-text-hl-run.log), [HashLink retry](logs/lime-text-hl-retry.log) and [hxcpp results](logs/lime-text-cpp-run.log).

## Retained evidence

The tested worktree matched the exact requested commit after all runs. The report retains raw logs, exit codes, selected classes, and the local verification scripts. The full-gate output was cleared after the gate. The remaining run-specific cache measured 1.1 GiB before cleanup.
