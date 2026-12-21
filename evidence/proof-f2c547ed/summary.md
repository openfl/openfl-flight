# Flight re-pin verification for f2c547ed

Review superseded cdc3934c with f2c547ed to include HashLink format module packaging and third-party notices. I replayed the 21 delivered commits and independently applied the delivered aggregate diff to the same seed. The resulting Git trees were identical. The replay commit ID reflects local committer metadata. See the [tested tree](tested-tree.txt).

The two dependency commits were fetched by exact SHA from the approved GitHub repositories. Both tree IDs match the submitted provenance. Cargo inputs were populated with `cargo fetch --locked` before starting the fresh SDK build with networking disabled in Cargo. See the [source pins](pins.tsv) and [Cargo fetch](logs/cargo-fetch.log).

The earlier [0a9cb9eb verification](../proof-0a9cb9eb/summary.md) recorded one failed method on both Lime regression runtimes, `ui.WindowOrderTest.testWindowsAreStackedAsAsked`, and skips caused by the local Xvfb setup. The text suite then needed a separately built HashLink format module. The new gate and text replay use the candidate's own packaged module.

## Desktop SDK and source patches

The fresh Linux64 desktop SDK built offline with stock Stage3D enabled and exit 0. The independent source checker exited 0 and printed four PASS lines for the web pointer, Flight canvas, SDL drop events, and bindgen pointer patches. The first patch-check launch rejected the local dependency symlink as an untracked entry. I excluded that symlink from the checkout's local Git status and reran the unchanged checker. See the [SDK log](logs/sdk-build.log), [SDK artifact manifest](sdk-Linux64.json), and [patch-check log](logs/source-patches-launch.log).

The serial full gate is underway.
