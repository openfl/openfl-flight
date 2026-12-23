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
