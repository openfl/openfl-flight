# Targeted verification of 9f37bb39

The delivered patch series was replayed from the parcel seed. A separate application of the aggregate diff produced the identical Git tree. The Flight pins and desktop SDK inputs match the verified 6c5ebe6f SDK, which was reused. See the [tested tree](tested-tree.txt).

The preceding b8874cad result stands at the content-identical 181f7ce4 rebase per Review. See the [WebSocket and FileWatcher matrix](../proof-b8874cad/summary.md).

Review rebased 9f37bb39 to 80ff6294. The two delivered aggregate diffs are byte-identical. The run stayed on the verified 9f37bb39 replay and is recorded under its original head.

ScreenKeyboardTest passed 8/8 methods and 15/15 assertions on SDL HashLink and SDL hxcpp. Chromium passed 7/7 methods and 11/11 assertions. All five Lime compile gates passed, covering the default Lime832Compile native build and Lime 8.3.2 and 8.4 browser builds in plain and stock OpenFL modes. See the [unit totals](lime-summary.tsv) and [exit codes](check-exits.tsv).

The initial FileWatcher launch hit a staging-path ENOENT before running its comparisons. I reran the unchanged project runner through the verified scratch path and retained its output under the requested evidence folder.

Both FileWatcher probes passed on HashLink and hxcpp, for four passing runs. See the [runner log](logs/filewatcher-replay.log) and [per-probe output](filewatcher/).

The 27-class hxcpp regression passed all 642 assertions, with 240 methods passing and 11 skipped. Window stacking passed. See the [method results](lime-methods.tsv) and [regression log](logs/lime-regression-cpp-run.log).
