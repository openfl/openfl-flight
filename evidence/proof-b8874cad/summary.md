# Targeted verification of b8874cad

The delivered commits were replayed from the parcel seed. Independently applying the aggregate diff produced the same Git tree. The Flight pins and SDK build inputs matched the verified 6c5ebe6f SDK, which was reused. See the [tested tree](tested-tree.txt).

Stock WebSocketTest recorded 19/20 method passes and 119/120 assertion passes on each native runtime. Both native runs failed only `testAConnectThatTakesTooLongTimesOut`, line 156, with `expected 2 but it is 1`. Review identified that result as stock sandbox behavior when the connection fails immediately. Chromium HTML5WebSocketTest passed 4/4 methods and 11/11 assertions.

LocalSocketTest passed 11/11 methods and 263/263 assertions on each native runtime, and 8/8 methods and 56/56 assertions on Chromium. All five Lime compile gates passed. See the [test totals](lime-summary.tsv) and [method results](lime-methods.tsv).

The 27-class hxcpp regression passed 642/642 local assertions. It recorded 240 method passes and 11 skips, including four xprop-dependent compositor checks. Window stacking passed. See the [regression log](logs/lime-regression-cpp-run.log).

For FileWatcher I applied Builder's corrected test-only changes after the other runs. The [four changed paths](filewatcher-patch-paths.txt) add the separate LimeFileWatcher84Probe and its runner, and the original lifecycle probe source matches the original tree. The first runner invocation passed both HashLink checks and stopped before hxcpp tests because its isolated registry lacked hxcpp. I registered the existing toolchain and reran the same runner.

The corrected runner exited 0 with all four passes. Both HashLink and hxcpp passed the original lifecycle probe and the new Lime 8.4 handle and dispose probe. See the [runner output](logs/filewatcher-run.log).
