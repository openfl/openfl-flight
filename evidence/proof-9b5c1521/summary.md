# Verification of 9b5c1521

The test tree was reconstructed from the exact squashed Review parcel applied to its declared seed. The Linux64 Flight desktop SDK was rebuilt offline from that tree with stock Stage3D and Flight-hx a659a6e6. The rebuild exited 0 and produced the desktop package used by the Lime and Flight app checks. See the [tested tree](tested-tree.txt), [build log](logs/rebuild.log), and [SDK manifest](rebuilt-sdk-Linux64.json).

## Lime 8.4 HashLink checks

The six focused classes reported all 66 methods. Of these, 57 passed, four failed, and five had environmental skip traces. Utest reported 152/156 passing assertions. The four failing methods covered a frame drawn during application backgrounding, exclusive fullscreen at the requested display mode, fallback to software after two GL pixel format refusals, and transparent native window creation. The initial runner built the binary but a concurrent script edit interrupted the launch. The runtime-only retry used that binary and completed with exit 1. See the [class counts](lime-classes.tsv), [method outcomes](lime-methods.tsv), and [runtime log](logs/unit-focused-hl-run.log).

All registered app, system, and ui classes were selected. The combined 65-class build exited 1 and identified 16 classes with compile errors. A second build removed those 16 test classes from the selector and compiled all 49 remaining classes. The runtime reported 286 methods from 36 classes, with 256 passes, 12 failures, and 18 environmental skips. The other 13 compiled classes emitted no method records on HashLink/Linux. Utest reported 708/723 passing assertions and exit 1. The runtime reproduced the four focused failures and added seven UserDirectoryTest methods whose expected directories resolved to null and the previously observed WindowOrderTest stacking failure. See the [65-class report](lime-regression-classes.tsv), [combined compile diagnostics](logs/unit-regression-hl-build.log), and [49-class runtime log](logs/unit-regression-available-hl-run.log).

The method counts apply the checked-in harness's environmental skip classification. The assertion totals are Utest's raw counters. A method with a skip trace may already have performed some assertions.

## Lime 8.4 hxcpp checks

The six focused classes built with exit 0 and reported all 66 methods without an abort. The outcome for every method matched HashLink. There were 57 passes, four failures, and five environmental skips. Utest reported 152/156 passing assertions and exit 1. See the [C++ runtime log](logs/unit-focused-cpp-run.log) and [class counts for both runtimes](lime-classes.tsv).

## Full gate first attempt

The shared filesystem reached zero free space while linking the C++ LimeContextLossSmoke probe at step 84. The linker reported “No space left on device.” Step 86 then could not launch that executable. I stopped the gate while step 87 was running. Of the 86 completed commands, 84 returned 0 and two failed as described. Step 83 is the last consecutive successful checkpoint. See the [partial step table](gate-interrupted-steps.tsv) and [linker log](logs/gate-interrupted-L101.log).

## Full gate completion and clipboard replay

The gate resumed at step 84 with the first 83 successful commands and outputs retained. Disk availability caused two brief pauses during later native builds. Step 84 and its dependent runtime step passed after resuming.

The completed per-command gate recorded 227 successes and one failure over all 228 steps. The wrapper exited 0. Its only nonzero command was the HashLink public clipboard probe at step 165. The probe reported “Clipboard did not observe the external replacement” after its peer reported success. The corresponding hxcpp step and all six URLLoader wire steps passed. An isolated post-gate rerun of the same HashLink command and binary returned 0. See the [per-command results](gate-steps.tsv), [failure log](gate-steps/165-L212.log), and [clipboard rerun](logs/gate-clipboard-retry-L212.log).

No HaxeFlixel catalog ran on this head.

## Workspace disk usage

I measured 82.38 GiB in repo/build-cache during the initial inventory. After cleanup, it measured 69.51 GiB. The evidence tree measured 319.7 MiB and the Quimby cache directory was empty apart from its 4 KiB directory allocation. I staged and cleared 20.01 GiB by allocated size through Quimby, covering finished hxcpp caches and regenerated Flight runtime library copies. The initial inventory overlapped the first cleanup. Hardlinked library copies can share allocation with the preserved SDK.

The completed 9b5c1521 gate output measured 1.83 GiB before clearing its duplicate runtime copies. The reused gate hxcpp cache measured 1.02 GiB at cleanup. The separate hxcpp caches for the previous serial Window retries and the current focused run measured 100.1 MiB and 95.5 MiB, respectively. The desktop SDK build used the 544 MiB offline Cargo registry cache, which remains available. I preserved logs, screenshots, evidence tables, and offline input bundles.
