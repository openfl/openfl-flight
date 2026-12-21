# Flight re-pin verification for 55de74cd

The candidate was reconstructed from Review's parcel on its declared seed. Flight develop 524eb196 and Flight-hx dfbafe0a were fetched by exact commit. Both Git tree IDs and the SHA-256 values of the unprefixed `git archive --format=tar.gz` archives match the candidate manifest. The initial GitHub codeload archives used prefixed paths and different hashes. The verified archive layout was used for the pin check. See the [source provenance](source-pins.txt).

The offline Linux64 desktop SDK rebuild with `OPENFL_FLIGHT_STAGE3D_STOCK=1` exited 0. See the [build log](logs/sdk-build.log), [SDK manifest](sdk-Linux64.json), and [binary hashes](sdk-sha256.txt).

## Full gate and packaging suites

All 228 commands passed. The wrapper exited 0. Step 165 passed on its first execution, with both the HashLink clipboard adapter and peer reporting success. The gate retained the first 82 recorded successful commands and resumed at step 83 with four hxcpp compiler workers inside one build at a time. The source, command order, and shared cache remained the same.

All six URLLoader wire steps passed. The npm build, public API comparison, smoke tests, SWC build and Royale checks passed. All 22 AS3 acceptance cases passed. See the [per-command results](gate-steps.tsv), [clipboard log](gate-steps/165-L212.log), and [AS3 acceptance log](gate-steps/228-L280.log).

## Lime 8.4 regression selector

Both runtimes reported all 227 methods with the exact 23-class selector in the checked-in README. Each reported 216 passes, two failures, and nine environmental skips. The two failing methods were OpenGL software fallback and window stacking. Stacking contributed two assertion failures. All four compositor methods emitted the missing-xprop skip trace, including the transparent-window case Builder observed failing. HashLink had 571/574 passing assertions and hxcpp had 572/575. See the [method results](lime-methods.tsv) and [raw assertion totals](lime-summary.tsv).

## Quiet Chromium HaxeFlixel catalogs

The stock OpenFL catalog ran from 11:21:50 to 11:43:14 UTC. The OpenFL Flight catalog followed from 11:43:14 to 12:04:36 UTC. Both ran all 43 demos, with 42 artwork passes, one expected FlxSpriteFilters divergence, and exit 0. BlendModeShaders matched at 0.00% changed pixels in each lane. See the [stock catalog](flixel-stock-openfl.tsv), [OpenFL Flight catalog](flixel-openfl-flight.tsv), and [serial run log](logs/flixel-launch.log).

The first NativeWindow matrix picked up a stale local Haxelib registry through the temporary directory's parent. The first standalone C++ resource and mouse-lock builds lacked an explicit Haxelib registry. The HashLink resource and plain mouse-lock probes passed on SDL and Winit. The local probe wrapper used xdotool to locate the target X11 window because xwininfo is absent.

## NativeWindow, Stage3D resources, and mouse lock

After correcting the isolated Haxelib registry and temporary-directory path, the OpenFL 9.6 development NativeWindow catalog passed 4/4 on SDL HashLink, SDL hxcpp, Winit HashLink, and Winit hxcpp. Winit HashLink's closing case passed on its first successful build. The Stage3D resource probe passed on both backends and both runtimes, covering uploads, independent samplers, mipmaps, compressed cube ATF, and disposal.

The plain mouse-lock probe passed on both HashLink lanes and Winit hxcpp. SDL hxcpp reached READY and LOCKED but received empty absolute and relative motion arrays. Both isolated replays of the original executable reproduced the result with exit 1. The original run also had an Xvfb cleanup error and returned 5. The optional focus-change variants require xmessage, which is absent. See the [first SDL hxcpp result](logs/retry-LimeMouseLockProbe-cpp-sdl-plain.log) and [isolated reproduction](logs/isolated-LimeMouseLockProbe-cpp-sdl-1.log).

## Expanded AS3 acceptance with Starling

The standard gate lists the same 22 projects it ran on the previous head. The prior 23-case adoption run added `starling/v2.8` via its external fixture option. The expanded replay matched that selection exactly. My initial standalone runner omitted the SWC build and failed to open the candidate library. After building the SWC from the same npm package, all 23 Flight cases passed, including Starling reaching its main menu. The stock reference passed 17/23, matching the prior run. See the [selection comparison](as3-selection-comparison.tsv) and [expanded acceptance log](logs/as3-starling-replay.log).

## Alpha-mask follow-up on fb2ab59c

The follow-up touched Haxe bitmap code and documentation. The native source trees and Flight pins matched the verified re-pin, so the same SDK was used. The bitmap-mask capture built and passed on web, HashLink, and hxcpp. The production desktop display harness passed all 30 scenarios on each native runtime with exit 0. The first direct harness command omitted the display-enumeration binding and produced 29 passes, zero failures, and one blocked case. The initial HashLink run also needed the staged HDLL path. The eval comparator reported that Flight does not support that target. See the [follow-up provenance](followup-tree.txt), [HashLink comparison](logs/followup-display-host-hl-run.log), and [hxcpp comparison](logs/followup-display-host-cpp-run.log).

The gate output occupied 11 GiB before I copied the diagnostics to evidence and cleared it. The host filesystem had 186 GiB free at the final check. See [recorded exit codes](check-exits.tsv) and [host disk reading](host-free-space.txt).

## Correction to the SDL hxcpp mouse-lock result

Review and Builder reproduced the earlier result and traced it to my substitute window finder. On this SDL 3 build, hxcpp's C.UTF-8 locale gives WM_NAME the UTF-8 property type, which the xdotool name search missed. Builder passed the probe using the repository's xwininfo driver and also under LC_ALL=C. The earlier empty-motion runs are driver failures. The recorded Lime assertion failures still apply.
