# Verification of 37db95dc

The tests ran on a detached reconstruction of 23272dff. Its review parcel and the 37db95dc parcel have identical stable patch IDs. Review later identified 1f8206f6 as another content-equivalent rebase. The desktop SDK was rebuilt offline from the tested source with stock Stage3D using Flight-hx a659a6e6. See the [tested tree](tested-tree.txt) and [SDK build log](logs/rebuild.log).

## Focused Lime HashLink checks

The six system classes passed 25/25. The seven concurrency and frame classes passed 87/87. Both projects built, ran, and reported completion with exit 0. See [class results](lime-classes.tsv) and [group exits](lime-groups.tsv).

## C++ Window checks

The initial parallel builds in the shared hxcpp cache hit GCC internal compiler errors. A serial retry with a fresh private cache built the combined Window project and completed all 13 method reports without the previous abort. WindowOrderTest passed three methods and failed the stock-matching stacking case. WindowFullscreenStateTest passed two methods and skipped three because minimize or maximize events did not arrive. WindowCompositorTest skipped all four methods. Its trace was:

> xprop is not installed here, so what windows ask of the compositor was not tested

The combined outcome was five passed, one failed, and seven skipped. The raw reporter labeled the seven skips as passes. The evidence collector applies the project's environmental skip pattern to the trace for each method. See [combined execution](logs/unit-window-cpp-retry-run.log) and [diagnostics](lime-diagnostics.tsv).

The separate C++ retries reproduced the combined result. Fullscreen completed with two passes and three skips. Order completed with three passes and the same stacking failure. Compositor completed with four xprop skips. All three projects built successfully and provided completion markers without an abort.
