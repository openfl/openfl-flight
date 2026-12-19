# Verification of merged head aebd1004

The browser, fixture, suite, and per-command gate runs use a detached copy of the merged commit. The desktop gates reuse the pinned Flight SDK. The gate scratch tree provides the legacy `assets` path as a symlink to `openfl/assets` so the unchanged gate lines can open their fonts and images. An obsolete Flight web SDK failed bootstrap in preflight. The measured gate restarted with the pinned Flight checkout and its generated externs.

- All four standalone PublicDesktopTextProbe runs passed, including the eager auto-size checks on both SDL and Winit under HashLink and C++. See the [native probe logs](logs/).
- The JS browser catalog passed 106 with zero failures and the same 20 blocked. The text cases passed under the browser structural rules. See the [JS run](js-harness/run.log).
- The full OpenFL 9.5.2 suites matched the earlier paired totals, with 962/962 on Chromium and 985/985 on SDL HashLink. Both TextField projects passed 102/102 and both Functional builds retained their existing failure. The separate strict HashLink fixture for `text/text-field` still reports `fixture.autoSizeMutations.center.first.x` as 95.5 instead of 108. The documented empty-field x allowances cover different keys. See the [paired suites](suite-paired.tsv) and [strict fixture log](logs/native-catalog-hl-sdl.log).
