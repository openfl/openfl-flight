# Targeted verification for 86ea39d1

The 26 delivered commits were replayed from the parcel seed. An independent application of the aggregate diff produced the same tree. See [the tested tree](tested-tree.txt). The Flight and Flight-hx pins match [the preceding full matrix](../proof-f2c547ed/summary.md).

This is the follow-up for the HTML5 Flixel compile failure on f2c547ed and the new browser compile, input, and menu checks. The targeted checks are queued after completion of the preceding matrix.

Review reported that rebasing changed the head to 4931124a. The two delivered aggregate diffs were byte-identical, so the targeted run continued on the verified replay tree.

## Flixel HTML5

The stock OpenFL lane built and ran all 43 demos with lime-flight. Forty-two passed artwork comparison. FlxSpriteFilters showed its existing documented 2.61% divergence. The lane exited 0. The WindowDragDrop compile error from the preceding matrix did not recur. See the [stock OpenFL catalog](flixel-stock-openfl.tsv).
