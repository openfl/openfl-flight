# Verification of merged head aebd1004

The browser, fixture, suite, and per-command gate runs use a detached copy of the merged commit. The desktop gates reuse the pinned Flight SDK. The gate scratch tree provides the legacy `assets` path as a symlink to `openfl/assets` so the unchanged gate lines can open their fonts and images. An obsolete Flight web SDK failed bootstrap in preflight. The measured gate restarted with the pinned Flight checkout and its generated externs.

- All four standalone PublicDesktopTextProbe runs passed, including the eager auto-size checks on both SDL and Winit under HashLink and C++. See the [native probe logs](logs/).
- The JS browser catalog passed 106 with zero failures and the same 20 blocked. The text cases passed under the browser structural rules. See the [JS run](js-harness/run.log).
- The full OpenFL 9.5.2 suites matched the earlier paired totals, with 962/962 on Chromium and 985/985 on SDL HashLink. Both TextField projects passed 102/102 and both Functional builds retained their existing failure. The separate strict HashLink fixture for `text/text-field` still reports `fixture.autoSizeMutations.center.first.x` as 95.5 instead of 108. The documented empty-field x allowances cover different keys. See the [paired suites](suite-paired.tsv) and [strict fixture log](logs/native-catalog-hl-sdl.log).

## Stock Chromium and classifier replay

The 43-demo stock batch used the pinned Lime 8.4.0-rc.1 release. Both runtimes launched all 43 demos. Forty-two artwork rows passed. The original runner emitted a mismatch for FlxSpriteFilters at 2.607421875% because it looked for a percentage in the absent detail field. The isolated replay with the classifier fix (`6b985539`, rebased to `b7c6f829`) measured the identical fraction, classified it as KNOWN DIVERGENCE within the recorded 3% bound, and exited 0. See the [original batch](stock-openfl-web.tsv) and [fixed replay](stock-openfl-web-filters-fixed.tsv).

## Native strict fixture follow-ups

The strict SDL fixture in both native runtimes measured center.first.x = 95.5 against 108 and right.first.x = 141 against 166. At `e7fcc7fa` it stopped on center.first.x because the allowance values were reversed. At `9660484b` both runtimes advanced to center.second.x and reported 45 against 108. The measured right.second.x was 40. At `b789ac59` both HashLink and hxcpp passed. The last replay reused the executables from `9660484b` after verifying that the only tree changes were fixture data, documentation and the browser classifier. The native harness reads fixtures from its working directory, so it used the corrected fixture from the new checkout. The diagnostic build printed the measurements before calling the unchanged strict comparator.

## Step-by-step flight-app gate

The new baseline is **207 passed, 11 failed out of 218 commands**. The trace tallies each build or check invocation, including loop iterations, and continues after a failed command. It preserves the gate's order, source lines and original exit statuses. The shell's final exit was 0 because the script's explicit final status only checks the API audit. The per-command tally records the 11 failures.

PublicDesktopTextProbe passed on HashLink and hxcpp under both SDL and Winit within the gate. See steps 181, 182, 197 and 198. The failures were a browser RenderEvent timeout, two NativeImageCodecSmoke compile failures and their downstream launch failures, two native bitmap operation failures, two portable-draw comparisons, and two SDL public-stage blur extent checks.

See the [complete command tally](gate-steps.tsv) and [first error for each failed command](gate-failures.tsv).
