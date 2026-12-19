# Verification of review head 48895be5

The parcel was reconstructed in a detached worktree. The `native/` and `host/native/` trees matched the SDK producer at 71dcf77f, and both cached SDK binary hashes verified. See the [tested tree and SDK provenance](tested-tree.txt).

## Native cURL and Lime net classes

The shipped LimeCurlProbe passed its easy and multi loopback checks on both HashLink and C++. These runs use the test's Lime 8.4 version-info assertion from the reviewed head. See the [HashLink log](logs/curl-hl-loopback.log) and [C++ log](logs/curl-cpp-loopback.log).

All six Lime net classes built with the default native `lime-curl` define and completed. The same generated HashLink launcher was used for both passes of the sweep.

| Lime class | Replayed result |
| --- | --- |
| CURLTest | 3/3 |
| CURLMultiTest | 8/8 |
| HTTPRequestMethodsTest | 15/15 |
| HTTPRequestRedirectTest | 23/23 |
| HTTPRequestResponseTest | 22/23. `testInvalidUTF8BecomesReplacementCharacters` failed in both runs. |
| HTTPRequestTransferTest | 23/23 initially. The replay reported 22/23 when `testCancellingAnotherRequestFromAProgressHandler` failed. |

The response assertion truncated its JSON line and interrupted the initial sweep collector. The replay collector confirmed that method's failure in the utest text report and retained the truncated marker. See the [replayed class results](lime-net.tsv) and the [first response log](lime-first/net.HTTPRequestResponseTest/run.log). The first transfer log and its structured outcome are also preserved.

## OpenFL net projects

The three runnable paired projects in each pinned OpenFL edition were Socket, URLLoader, and URLRequest. The URLStream directories contain only placeholders.

| Edition | Runtime | Socket | URLLoader | URLRequest |
| --- | --- | --- | --- | --- |
| 9.5.2 | SDL HashLink | 8/8 | 8/8 | 17/17 |
| 9.5.2 | Chromium | 2/2 | 8/8 | 17/17 |
| 9.6 | SDL HashLink | Build exit 1 | 8/8 | 17/17 |
| 9.6 | Chromium | 2/2 | 8/8 | 17/17 |

The 9.6 SDL HashLink Socket project's `lime_cffi`-guarded test setup references `haxe.Timer.sRunningTimers`, which this compiler does not expose. The three projects and their command exits are recorded in the [paired table](openfl-net-paired.tsv), with the [Socket build log](matrix/9.6.0-dev-flight-sdl-hl/socket/build.log) preserving the compiler diagnostics.

## Full gate and HTTP/1.1 wire baseline

All 228 gate commands passed and the wrapper exited 0. The tally includes the 222 prior gate commands, two new wire-probe builds, and four new wire-probe executions. SDL and Winit reported `OPENFL_NATIVE_HTTP_WIRE_OK` on both HashLink and C++. The standalone cURL builds and runs reported above are outside the gate tally.

The [paired gate results](gate-paired.tsv) align the unchanged commands with 71dcf77f. The [wire-probe command index](wire-probe/steps.tsv) and its six logs preserve the shared HTTP/1.1 reader baseline.
