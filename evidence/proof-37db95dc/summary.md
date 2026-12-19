# Verification of 37db95dc

The tests ran on a detached reconstruction of 23272dff. Its review parcel and the 37db95dc parcel have identical stable patch IDs. Review later identified 1f8206f6 as another content-equivalent rebase. The desktop SDK was rebuilt offline from the tested source with stock Stage3D using Flight-hx a659a6e6. See the [tested tree](tested-tree.txt) and [SDK build log](logs/rebuild.log).

## Focused Lime HashLink checks

The six system classes passed 25/25. The seven concurrency and frame classes passed 87/87. Both projects built, ran, and reported completion with exit 0. See [class results](lime-classes.tsv) and [group exits](lime-groups.tsv).

## C++ Window checks

The initial parallel builds in the shared hxcpp cache hit GCC internal compiler errors. A serial retry with a fresh private cache built the combined Window project and completed all 13 method reports without the previous abort. WindowOrderTest passed three methods and failed the stock-matching stacking case. WindowFullscreenStateTest passed two methods and skipped three because minimize or maximize events did not arrive. WindowCompositorTest skipped all four methods. Its trace was:

> xprop is not installed here, so what windows ask of the compositor was not tested

The combined outcome was five passed, one failed, and seven skipped. The raw reporter labeled the seven skips as passes. The evidence collector applies the project's environmental skip pattern to the trace for each method. See [combined execution](logs/unit-window-cpp-retry-run.log) and [diagnostics](lime-diagnostics.tsv).

The separate C++ retries reproduced the combined result. Fullscreen completed with two passes and three skips. Order completed with three passes and the same stacking failure. Compositor completed with four xprop skips. All three projects built successfully and provided completion markers without an abort.

## Openfl-flight HaxeFlixel Chromium replays

The first full catalog ran all 43 demos in the recorded order. It had 40 artwork passes, the expected FlxSpriteFilters divergence at 3.15%, and two other failures. FlxClothSprite exceeded its artwork bound at 2.51%. Transitions timed out waiting for stable, nonblank artwork. BlendModeShaders passed at 0.00% changed pixels. See the [first catalog and run order](openfl-flight-web-first.tsv).

The second full catalog ran the same 43 demos in the same order. It recorded 41 artwork passes and the expected FlxSpriteFilters divergence. Its remaining entry, CollisionAndGrouping, timed out on the stock reference while waiting for a stable frame. The candidate passed. FlxClothSprite and Transitions passed on this replay. BlendModeShaders matched at 0.00% in both full runs, so neither reproduced the earlier mismatch. Both full catalog exits were 1. See the [second catalog and run order](openfl-flight-web-second.tsv) and the captured BlendModeShaders reference and candidate frames under each lane in `flixel/`.

## Full Flight app gate

The gate exited 0. All 228 commands returned 0, including the six URLLoader wire commands at steps 173, 174, 191, 192, 209, and 210. Every command matched the recorded 228-step baseline with the same exit code. See the [step table](gate-steps.tsv), [baseline comparison](gate-paired.tsv), and [gate log](logs/gate-final.log).

## Earlier browser load flakes

Review classified the intermittent results below as load or timing flakes. The openfl-flight catalogs were running alongside C++ gate builds.

| Product and run ID | Demo | Observation | Recovery |
| --- | --- | --- | --- |
| b24d3b0a `openfl-flight-web` | BlendModeShaders | 81.59% changed pixels | `openfl-flight-web-blend-shaders-control` and both 23272dff catalogs passed at 0.00%. |
| 23272dff `openfl-flight-web-first` | FlxClothSprite | 2.51% changed pixels | `openfl-flight-web-second` passed at 0.67%. |
| 23272dff `openfl-flight-web-first` | Transitions | Candidate stable-frame timeout | `openfl-flight-web-second` passed at 0.00%. |
| 23272dff `openfl-flight-web-second` | CollisionAndGrouping | Stock reference stable-frame timeout | The first replay passed. The sequential reruns below provide the follow-up. |

## Sequential browser reruns after the gate

The stock OpenFL catalog started at 20:33:14 UTC on December 19, after the gate exited. It finished at 20:53:30 UTC with 42 artwork passes, one known FlxSpriteFilters divergence at 2.61%, and exit 0. Both reference and candidate ran successfully for every demo. The OpenFL Flight catalog started as soon as stock exited. See the [stock catalog](stock-openfl-web-quiet.tsv).

OpenFL Flight finished at 21:13:05 UTC with 42 artwork passes, one known FlxSpriteFilters divergence at 3.15%, and exit 0. Both reference and candidate ran successfully for every demo. BlendModeShaders, FlxClothSprite, Transitions, and CollisionAndGrouping passed in both sequential catalogs. BlendModeShaders matched at 0.00% in both. There were no repeat browser failures. See the [OpenFL Flight catalog](openfl-flight-web-quiet.tsv) and [sequential run log](flixel-quiet.log).
