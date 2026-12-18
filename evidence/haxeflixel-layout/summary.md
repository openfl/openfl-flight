# HaxeFlixel layout gate

All 43 expanded demos ran through the paired gate on the supplied layout
tree at Flight `29972c0c`, using Lime 8.3.2 and OpenFL 9.5.2 as the reference.
The prior stock OpenFL Chromium run had zero candidate builds and runs.

| Candidate | Runtime | Backend | Reference ran | Candidate ran | Paired pass |
| --- | --- | --- | ---: | ---: | ---: |
| openfl-flight | cpp | sdl | 43/43 | 42/43 | 42/43 |
| openfl-flight | cpp | winit | 43/43 | 42/43 | 42/43 |
| openfl-flight | hl | sdl | 43/43 | 42/43 | 42/43 |
| openfl-flight | hl | winit | 43/43 | 42/43 | 42/43 |
| openfl-flight | web | browser | 43/43 | 41/43 | 40/43 |
| stock-openfl | cpp | sdl | 43/43 | 42/43 | 42/43 |
| stock-openfl | cpp | winit | 43/43 | 42/43 | 42/43 |
| stock-openfl | hl | sdl | 43/43 | 42/43 | 42/43 |
| stock-openfl | hl | winit | 43/43 | 42/43 | 42/43 |
| stock-openfl | web | browser | 43/43 | 32/43 | 18/43 |

- [Named failures by route](failures-by-demo.txt)
- [Failure details and log paths](failures.tsv)
- [All paired demo outcomes and prior baseline](paired-demos.tsv)
- [Run notes and evidence scope](run-notes.txt)
