# HaxeFlixel gate after B-12

The full replay covers 430 paired demo outcomes on tree 8a5a5dfa.
The real reference is Lime 8.3.2 with OpenFL 9.5.2.

| Candidate | Runtime | Backend | Previous paired | B-12 paired | Reference passed | New passes | Lost passes |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| openfl-flight | cpp | sdl | 42/43 | 43/43 | 43/43 | 1 | 0 |
| openfl-flight | cpp | winit | 42/43 | 43/43 | 43/43 | 1 | 0 |
| openfl-flight | hl | sdl | 42/43 | 43/43 | 43/43 | 1 | 0 |
| openfl-flight | hl | winit | 42/43 | 43/43 | 43/43 | 1 | 0 |
| openfl-flight | web | browser | 40/43 | 39/43 | 42/43 | 3 | 4 |
| stock-openfl | cpp | sdl | 42/43 | 42/43 | 43/43 | 1 | 1 |
| stock-openfl | cpp | winit | 42/43 | 42/43 | 43/43 | 1 | 1 |
| stock-openfl | hl | sdl | 42/43 | 42/43 | 43/43 | 1 | 1 |
| stock-openfl | hl | winit | 42/43 | 42/43 | 43/43 | 1 | 1 |
| stock-openfl | web | browser | 18/43 | 37/43 | 43/43 | 19 | 0 |

The paired results contain 30 new passes and 8 lost passes.
Stock OpenFL Chromium compares BlendModes against the real Lime reference.

- [Named new passes, lost passes and remaining failures](named-outcomes.txt)
- [Raw failure details and reference results](failures.tsv)
- [All per-demo outcomes](paired-demos.tsv)
- [Run notes](run-notes.txt)

The initial browser results are retained in the paired counts. Browser cases that hit the 90-second runner timeout were replayed after the full gate. [Timeout replay outcomes](timeout-replay.tsv)
