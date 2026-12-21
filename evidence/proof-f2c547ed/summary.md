# Flight re-pin verification for f2c547ed

Review superseded cdc3934c with f2c547ed to include HashLink format module packaging and third-party notices. I replayed the 21 delivered commits and independently applied the delivered aggregate diff to the same seed. The resulting Git trees were identical. The replay commit ID reflects local committer metadata. See the [tested tree](tested-tree.txt).

The two dependency commits were fetched by exact SHA from the approved GitHub repositories. Both tree IDs match the submitted provenance. Cargo inputs were populated with `cargo fetch --locked` before starting the fresh SDK build with networking disabled in Cargo. See the [source pins](pins.tsv) and [Cargo fetch](logs/cargo-fetch.log).

The earlier [0a9cb9eb verification](../proof-0a9cb9eb/summary.md) recorded one failed method on both Lime regression runtimes, `ui.WindowOrderTest.testWindowsAreStackedAsAsked`, and skips caused by the local Xvfb setup. The text suite then needed a separately built HashLink format module. The new gate and text replay use the candidate's own packaged module.
