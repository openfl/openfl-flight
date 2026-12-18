# OpenFL B-9 proof matrix

All 592 project-route outcomes are recorded for Flight 29972c0c
and Flight-hx a659a6e6 on product tree aea2613d96fc53924d2515f4130144bbea59dbb4.
The comparison uses the previous layout evidence and includes the
9.5.2 stock OpenFL over Flight Lime Chromium route.

| Edition | Flight route | Layout paired | B-9 paired | B-9 N/A |
| --- | --- | ---: | ---: | ---: |
| 9.5.2 | flight-sdl-hl | 985/985 | 985/985 | 0 |
| 9.5.2 | flight-winit-hl | 985/985 | 985/985 | 0 |
| 9.5.2 | flight-sdl-cpp | 986/986 | 986/986 | 0 |
| 9.5.2 | flight-winit-cpp | 986/986 | 986/986 | 0 |
| 9.5.2 | flight-chromium | 962/962 | 962/962 | 0 |
| 9.5.2 | flight-npm-esm | 570/572 | 570/572 | 0 |
| 9.5.2 | flight-lime-chromium | 964/964 | 964/964 | 0 |
| 9.6.0-dev | flight-sdl-hl | 1076/1293 | 1219/1271 | 20 |
| 9.6.0-dev | flight-winit-hl | 1076/1293 | 1219/1271 | 20 |
| 9.6.0-dev | flight-sdl-cpp | 1079/1297 | 1223/1275 | 20 |
| 9.6.0-dev | flight-winit-cpp | 1079/1297 | 1223/1275 | 20 |
| 9.6.0-dev | flight-chromium | 1086/1263 | 1199/1248 | 13 |

The gate recorded 93 not-applicable case-route outcomes. The pass totals exclude them.
The named regression comparison found 0 lost case-route passes among cases that passed both stock references.

- Samples for `html5` recorded 25 passes, 0 failures, 2 expected failures, and 5 skips.
- Samples for `neko` recorded 25 passes, 0 failures, 2 expected failures, and 5 skips.
- Samples for `cpp` recorded 25 passes, 0 failures, 2 expected failures, and 5 skips.

The original standard npm build failed the 170 kB byte-array budget
at 170,243 minified bytes and 45,495 gzipped. Its emitted package was
used for the ESM matrix. The separate standard build with the 171 kB
budget patch passed.

- [Paired project matrix](paired-matrix.tsv)
- [Named regressions and logs](regressions.tsv)
- [Named case changes](case-delta.tsv)
- [Not-applicable cases](not-applicable.tsv)
- [All failures and logs](failures.tsv)
- [Paired samples](paired-samples.tsv)
- [Run notes](run-notes.txt)
