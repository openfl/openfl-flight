# Targeted verification of 548ba63c

The two delivered commits were replayed from the parcel seed. A separate application of the delivered aggregate diff yielded the same Git tree. The native SDK inputs and Flight pins match the verified 6c5ebe6f build, which supplied the SDK. See the [tree provenance](tested-tree.txt).

| Check | Result |
| --- | --- |
| Stock LocalSocketTest on SDL HashLink | 11/11 methods and 263/263 assertions |
| Stock LocalSocketTest on SDL hxcpp | 11/11 methods and 263/263 assertions |
| Stock LocalSocketTest on Chromium | 8/8 methods and 56/56 assertions |
| Lime compile gates | 5/5 |
| 27-class hxcpp regression | 642/642 raw assertions, 240 method passes, 11 skips, zero failures |

The compile gates covered the default Lime832Compile HashLink build and Lime832Compile and Lime84Compile in plain and stock-OpenFL browser configurations. All exited 0. The regression exited 0, and WindowOrderTest passed. The local raw assertion count was 642 against the requested reference count of 643. Four compositor methods traced skips for missing xprop. The other seven skips concerned multi-display, window state events, and OpenGL attributes. See the [assertion totals](lime-summary.tsv), [method outcomes and traces](lime-methods.tsv), and [recorded exit codes](check-exits.tsv).
