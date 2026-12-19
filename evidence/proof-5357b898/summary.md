# Verification of review head 5357b898

The review parcel was reconstructed in a detached worktree. The `host/native/` toolkit tree changed, so the desktop SDK was rebuilt offline with stock Stage3D. The SDK build exited 0. See the [tested tree](tested-tree.txt), [rebuild log](logs/rebuild.log), and [SDK artifact manifest](rebuilt-sdk-Linux64.json).

## Image compatibility

| Lime 8.4.0-rc.1 class | HashLink | C++ | Chromium |
| --- | ---: | ---: | ---: |
| ImageDecodeOutputTest | 13/13 | 13/13 | |
| ImageEncodeOutputTest | 7/7 | 7/7 | |
| ImageDecodeBufferTest | 9/9 | 9/9 | |
| ImageCodecTest | 59/59 | 59/59 | |
| ImageOperationOutputTest | 33/33 | 33/33 | |
| ImagePixelTest | 57/57 | | 61/61 |

HashLink classes ran individually in the full suite. The five C++ classes ran together in one generated Lime project. The browser ImagePixelTest ran as a focused project. All listed runs reported completion and exited 0. See the [per-class table](image-results.tsv) and [C++ runtime log](logs/image-cpp-run.log).

Stock OpenFL 9.5.2 over lime-flight in Chromium matched all 964 paired methods. Thirty-one projects built, with the same Functional build failure as in the prior replay. See the [paired project table](stock-chromium-paired.tsv).

## Full Lime HashLink sweep

All 188 classes were attempted with the same isolated project and generated launcher method as the 71dcf77f full sweep. No commands timed out. The [cumulative precffi table](../proof-lime84-precffi/classes.tsv) has the new post-imagecodec column.

| Metric | 71dcf77f | 5357b898 |
| --- | ---: | ---: |
| Classes built and reporting completion | 121 | 118 |
| Build failures | 67 | 70 |
| Classes with executed methods | 70 | 76 |
| Classes passing all executed methods with a clean exit | 53 | 62 |
| Methods executed | 1,262 | 1,357 |
| Methods passed | 1,189 | 1,307 |
| Methods failed | 73 | 50 |
| Methods not applicable | 3 | 3 |

Six formerly empty net classes executed tests. Nine classes newly passed all executed methods, including ImageDecodeBufferTest, ImageDecodeOutputTest, ImageEncodeOutputTest, and ImageWorkerTest. Three net classes lost build coverage. CURLEasyTest references `CURL.getErrorBuffer`, and HTTPRequestTest and HTTPSTest reference `HTTPRequest.verifyCertificates`. HTTPRequestTransferTest's sole failure was the sandbox proxy HTTP 403 on the nonexistent-host case, consistent with the prior stock run.

The [class movement table](class-movement.tsv) names the transitions. See also the [class outcomes](classes.tsv) and [first build diagnostics](build-failures.tsv).

## Full Flight app gate

All 228 gate commands passed in the initial run. The wrapper exited 0. Steps 191 and 209 passed on the first attempt with the standard gate environment, and no HashLink `fmt.hdll` retry was needed. The nine-case URLLoader wire probe passed on SDL and Winit under both runtimes. AS3 acceptance passed 22/22.

See the [per-command gate results](gate-steps.tsv), [comparison with a76fc748](gate-paired.tsv), and [wire-probe logs](wire-probe/steps.tsv).
