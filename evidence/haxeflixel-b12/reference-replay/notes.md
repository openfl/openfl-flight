# Isolated default Chromium replay

Review head c9f7aed9 was applied over the current integration equivalent
of 76c38c7a, c7d4e87f. Tested tree efc489dd75c77c54269a1a1d27e730d25b3c7043.
Each demo ran serially in its own gate invocation under Xvfb with the same
committed Chromium launcher and pinned reference inputs as the full run.

All three reference and candidate executions and artwork comparisons
passed. The FlxSound reference shows dark, centered button labels and
the values 0.5, 0.5, and 1. The FlxTrailArea reference shows the slider
labels and values. Both FlxPexParser captures show the instruction text
and flame. The original full-run evidence remains in place.

The initial launcher stopped with status 143 before recording any demo.
A fresh invocation completed all three replays.
