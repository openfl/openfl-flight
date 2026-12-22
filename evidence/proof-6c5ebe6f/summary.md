# Full re-pin verification at 6c5ebe6f

The 33 delivered commits were applied to the parcel seed. An independent application of the aggregate diff yielded the same Git tree. See [tree provenance](tested-tree.txt).

Flight-hx 5cc4ac98 and Flight bb3653c7 were fetched from their GitHub origins by full commit ID. See [pinned commits and trees](pins.tsv). Locked Cargo dependencies were prepared before the offline SDK build.

The serial matrix adds the full compatibility catalog on HashLink, hxcpp and Chromium, plus the Lime StorageVolume and SecureStorage selectors on HashLink and hxcpp. Result logs will be stored alongside this report.

## SDK and source patches

The fresh Linux64 desktop SDK built offline with stock Stage3D enabled and exited 0. The independent checker reported four source patch passes at bb3653c7 for the web pointer, Flight canvas, SDL drop events, and bindgen pointer patches. See the [SDK manifest](sdk-Linux64.json) and [patch check](logs/source-patches-launch.log).

## Browser and Lime compile checks

All 61 browser commands in the web section passed, including [DOM Stage3D](gate-steps/058-L066.log) and zoom at [DPR 1](gate-steps/060-L068.log) and [DPR 2](gate-steps/061-L069.log). The default Lime832Compile build, all four Lime browser compile variants, and the isolated [packaged HashLink format smoke](gate-steps/083-L107.log) also passed.

## Catalog amendment

Review requested the compatibility catalog at e0ccb523 and kept the rest of the matrix on 6c5ebe6f. The [second replay](catalog-tested-tree.txt) matched its delivered aggregate tree. Both revisions have the same native SDK build inputs and pins, so the catalog reuses the newly built SDK.

Review then superseded e0ccb523 with fa6a3d11 for the catalog only, adding text/font-fallback. See the [final catalog replay](catalog-fa6a3d11-tested-tree.txt).

## Full gate

The first pass completed 235 commands with 234 passes. SDL HashLink clipboard step 172 returned 5. The application reported `Clipboard did not observe the external replacement` and Xvfb reported a temporary-directory cleanup error. The identical application and driver passed on isolated replay. The gate wrapper completed the remaining steps and exited 0. The Winit HashLink pointer command passed on its initial run. Standard AS3 passed 22/22. See the [command table](gate-steps.tsv), [clipboard failure](gate-steps/172-L229.log), and [clipboard replay](logs/clipboard-sdl-hl-replay.log).

## Expanded npm and AS3

All expanded npm checks passed, including public API, smoke, Stage3D, both Royale checks, and offline pack. AS3 passed 23/23 with Starling reaching its main menu. The reference passed 17/23. Gate outputs were cleared before Flixel. See the [packaging log](logs/npm-launch.log) and [expanded AS3 log](logs/as3-starling.log).

## Flixel HTML5

Both serial lanes built and ran all 43 demos. Each had 42 artwork matches and the existing FlxSpriteFilters divergence. Both exited 0. See the [catalog totals](flixel-summary.tsv), [stock OpenFL results](flixel-stock-openfl.tsv), and [OpenFL Flight results](flixel-openfl-flight.tsv).

## Native windows, resources, mask, display and Scale9

NativeWindow passed 4/4 on each of the four SDL/Winit and HashLink/hxcpp combinations. The Stage3D resource probe passed all four lanes. Bitmap-mask capture passed on Chromium, HashLink, and hxcpp. Display passed 30/30 per native runtime, and all 20 Scale9 fixture runs passed. See the [native run log](logs/native-launch.log) and [Scale9 logs](logs/scale9-launch.log).

## Full compatibility catalog at fa6a3d11

| Target | Pass | Fail | Blocked |
| --- | ---: | ---: | ---: |
| HashLink | 128 | 0 | 0 |
| hxcpp | 128 | 0 | 0 |
| Chromium | 108 | 0 | 20 |

Both native catalogs passed the text cases, screen-window, and the new text/font-fallback scenario. The browser matched the expected count and returned 1 for its blocked cases. There were no failed scenarios on any target. See the [HashLink log](logs/catalog-hl.log), [hxcpp log](logs/catalog-cpp.log), [browser log](logs/catalog-browser.log), and [named browser blocks](catalog-browser-blocked.txt).

## Lime regression, text, curl and storage

Both 23-class runs reported 217 method passes, eight skips, and no failures. Both 27-class runs reported 240 passes, 11 skips, and no failures, including the window-stacking case. Both text runs passed 1,161 assertions and logged the local Japanese font fallback skip and italic-face substitution. HashLink used the candidate's packaged format module with an isolated runtime.

Proxy-free curl passed on both runtimes. HashLink recorded 49 passes, three skips, and 317 successful assertions. hxcpp recorded 47 passes, three skips, and 315 successful assertions after the same two stock-failing exclusions. The known handle-thread case passed on the first attempt. See the [normalized counts](lime-summary.tsv) and [method results](lime-methods.tsv).

StorageVolumeTest recorded five passes and one failure per runtime. The only failure was `system.StorageVolumeTest.testTheSystemVolumeIsListed`, line 109, `/ is not listed`. This workspace's root is mounted as overlay, and the candidate lists block-backed mounts whose sources start with `/dev/`. SecureStorageTest recorded two passes and 14 keyring-related skips on HashLink, and three passes and 15 keyring-related skips on hxcpp. The combined runs recorded 36 passing assertions and one failure on HashLink, and 38 passing assertions and one failure on hxcpp. See the [root mount](storage-root-mount.txt), [HashLink storage log](logs/lime-storage-hl-run.log), and [hxcpp storage log](logs/lime-storage-cpp-run.log).

## X11 mouse lock and drag

All four mouse-lock runs passed with `LC_ALL=C`. With `C.UTF-8`, the SDL hxcpp app reached READY and LOCKED and the xdotool name search returned no window, reproducing the expected lookup miss after the WM_NAME patch was removed. All four drag runs passed on SDL and Winit across both runtimes. See the [serial run](logs/mouse-launch.log) and [UTF-8 trace](logs/mouse-cpp-sdl-utf8.log).

The matrix is complete. The remaining failed assertion is the StorageVolume root-list case, reproduced on both runtimes. Browser catalog blocks and the UTF-8 window-name miss were expected. The clipboard gate failure passed on replay.
