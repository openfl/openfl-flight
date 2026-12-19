# Verification of review head d754c732

The review parcel was applied in a detached worktree. The `native/` tree matched 95044331, and `host/native/stage3d` changed. The desktop SDK rebuilt offline with `OPENFL_FLIGHT_STAGE3D_STOCK=1` using the pinned Flight-hx checkout. All three verification lanes used the fresh package. See the [tested tree](tested-tree.txt), [SDK build log](logs/rebuild.log), and [artifact manifest](rebuilt-sdk-Linux64.json).

## Lime 8.4.0-rc.1 HashLink

Each class built and ran in its own generated lime-flight project where compilation succeeded. The runtime entry point was the generated `TestMain` shell launcher, which exercises its HashLink `$_` fix. Counts below are test methods. All five classes had executed zero methods in the pre-b18 baseline.

| Class | Post-b18 outcome |
| --- | --- |
| ImageCodecTest | 59/59 passed |
| ImageOperationOutputTest | 33/33 passed |
| AudioBufferDecodeTest | 11/11 passed, with 18/18 utest assertions |
| ImageDecodeOutputTest | 3/13 passed. The three PNG tests passed. All ten failures involved JPEG pixel CRCs. |
| OpenGLTest | Build exit 1. Errors include missing NativeCFFI and Application.__backend, unresolved RENDER, and two writes to read-only properties. |

The [precffi comparison](../proof-lime84-precffi/classes.tsv) has the post-b18 column for the five retested classes. See the [class results](lime-classes.tsv) and per-class logs.

## OpenFL 9.6 Stage3D

The SDL HashLink project passed 18/18 paired cases with build and run exit 0. Three OpenFL internals cases were marked not applicable, consistent with the previous replay. See the [Stage3D results](stage3d/results.json) and [case delta](stage3d/case-delta.tsv).

## Full Flight app gate

All 218 gate commands passed and the wrapper exited 0. The four commands that failed in the 74bfde23 replay now pass. Those are the two native bitmap BevelFilter probes (107–108) and the SDL public-stage filter-recipe checks on HashLink and C++ (140–141). The final AS3 acceptance command passed all 22 samples.

The replay used the same per-command instrumentation as the prior run. During the replay, byte-identical copies of SDK libraries in completed scratch outputs were consolidated to conserve space. See the [command exit statuses](gate-steps.tsv), [comparison with 74bfde23](gate-paired.tsv), [gate log](logs/gate-final.log), and [scratch storage log](logs/scratch-library-dedup.log).
