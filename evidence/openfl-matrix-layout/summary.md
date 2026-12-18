# OpenFL layout and B-10 proof

The matrix records Flight `29972c0c` and Flight-hx `a659a6e6` on isolated
layout and B-10 product tree `f68f2f4f5331290c8f6e37e9a8375269bb987ec0`.
The parcel applies over `6ee1cce1`, which includes changes since the prior
proof. The comparison measures the combined tree.

| OpenFL | Flight route | Prior paired | Layout paired |
| --- | --- | ---: | ---: |
| 9.5.2 | flight-sdl-hl | 985/985 | 985/985 |
| 9.5.2 | flight-winit-hl | 984/985 | 985/985 |
| 9.5.2 | flight-sdl-cpp | 985/986 | 986/986 |
| 9.5.2 | flight-winit-cpp | 984/986 | 986/986 |
| 9.5.2 | flight-chromium | 959/962 | 962/962 |
| 9.5.2 | flight-npm-esm | 570/572 | 570/572 |
| 9.6.0-dev | flight-sdl-hl | 1076/1293 | 1076/1293 |
| 9.6.0-dev | flight-winit-hl | 1075/1293 | 1076/1293 |
| 9.6.0-dev | flight-sdl-cpp | 1078/1297 | 1079/1297 |
| 9.6.0-dev | flight-winit-cpp | 1077/1297 | 1079/1297 |
| 9.6.0-dev | flight-chromium | 1083/1263 | 1086/1263 |

The matrix has 14 case status changes, including 0 on stock routes.
There are 0 lost passes among cases that passed both stock runs.

| OpenFL | Route | Case | Prior | Layout |
| --- | --- | --- | --- | --- |
| 9.5.2 | flight-chromium | `TextFieldTest.test_mouseDownAndMouseUpEventAtSamePosition` | fail | pass |
| 9.5.2 | flight-chromium | `TextFieldTest.test_mouseDownMouseMoveAndMouseUpEvent` | fail | pass |
| 9.5.2 | flight-chromium | `TextFieldTest.test_setSelectionBetweenMouseDownAndMouseUp` | fail | pass |
| 9.5.2 | flight-sdl-cpp | `ClipboardRTFTest.test_getData` | fail | pass |
| 9.5.2 | flight-winit-cpp | `ClipboardRTFTest.test_getData` | fail | pass |
| 9.5.2 | flight-winit-cpp | `NativeWindowTest.test_activate` | fail | pass |
| 9.5.2 | flight-winit-hl | `NativeWindowTest.test_activate` | fail | pass |
| 9.6.0-dev | flight-chromium | `TextFieldTest.test_mouseDownAndMouseUpEventAtSamePosition` | fail | pass |
| 9.6.0-dev | flight-chromium | `TextFieldTest.test_mouseDownMouseMoveAndMouseUpEvent` | fail | pass |
| 9.6.0-dev | flight-chromium | `TextFieldTest.test_setSelectionBetweenMouseDownAndMouseUp` | fail | pass |
| 9.6.0-dev | flight-sdl-cpp | `ClipboardRTFTest.test_getData` | fail | pass |
| 9.6.0-dev | flight-winit-cpp | `ClipboardRTFTest.test_getData` | fail | pass |
| 9.6.0-dev | flight-winit-cpp | `NativeWindowTest.test_activate` | fail | pass |
| 9.6.0-dev | flight-winit-hl | `NativeWindowTest.test_activate` | fail | pass |

- Samples for `html5` recorded 25 passes, 0 failures, 2 expected failures, and 5 skips.
- Samples for `neko` recorded 25 passes, 0 failures, 2 expected failures, and 5 skips.
- Samples for `cpp` recorded 25 passes, 0 failures, 2 expected failures, and 5 skips.
- Stock OpenFL over Flight Lime on Chromium passed 964/964 paired cases.
- Lime CLI debug passed on Linux and HashLink after exposing the local haxelib registry.

The unmodified npm command stopped because the compiler lacked the
`flighthost` class path. The test retry used `HAXE_COMMAND` to pass `host/src`.
The sample runner passed the relocated `openfl/` directory via its local
command wrapper. The standard Lime CLI invocation could not find the
already supplied hxp dependency until its registry was linked locally.

- [Paired project matrix](paired-matrix.tsv)
- [All named case changes](case-delta.tsv)
- [Regressions on common stock cases](regressions.tsv)
- [Remaining suite failures](failures.tsv)
- [Paired sample outcomes](paired-samples.tsv)
- [Stock OpenFL over Flight Lime](stock-openfl-over-flight-lime.tsv)
- [Run notes](run-notes.txt)
