# Verification of review head 71dcf77f

Review's parcel was applied in a detached worktree. The `host/native/` source tree changed, so the SDK was rebuilt offline with stock Stage3D using the pinned Flight-hx checkout. The rebuild exited 0. Initial free space was 4.8 GB. Byte-identical SDK copies in completed scratch outputs were consolidated to recover space. See the [tested tree](tested-tree.txt), [SDK build log](logs/rebuild.log), and [artifact manifest](rebuilt-sdk-Linux64.json).

## Toolkit build timing

The benchmark built the same HashLink LimeCurlProbe twice into separate output directories. The first build's dedicated `FLIGHTHOST_NATIVE_CACHE` directory was empty. It produced one archive in 29.111 seconds. The warm build took 10.590 seconds and passed with the archive's hash, size, and modification time unchanged. See [timings](curl-timings.tsv) and the [warm archive inventory](curl-timing-warm-archives.json).

The initial NativeURLLoaderLoopback builds took 11.785 and 11.765 seconds and left the cache empty. A subsequent explicit cURL setup attempt lacked the Lime source path. The measured cURL benchmark includes that path and enables both Lime CFFI and cURL.

## Linkage and HTTP behavior

The HashLink `flighthost_curl.hdll` and the C++ `LimeCurlProbe` have no `libcurl.so` dependency in either `ldd` output or ELF dynamic entries. See [HashLink linkage](logs/curl-hl-ldd.log) and [C++ linkage](logs/curl-cpp-ldd.log).

The unmodified LimeCurlProbe stops at an assertion that `versionInfo(FIRST)` returns null, on both runtimes. This head returns the Lime 8.4 version record. A scratch copy checked the returned age, features, and version number, then passed the existing easy and multi loopback checks on both runtimes. The shipped probe was left unchanged. See the [scratch source](curl-replay-source/LimeCurlProbe.hx), [HashLink execution](logs/curl-replay-hl-loopback.log), and [C++ execution](logs/curl-replay-cpp-loopback.log).

Lime HTTPRequest passed its native loopback on both runtimes. Its source and OpenFL URLLoader both use `flighthost.NativeURLRequest`. The vendored cURL binding is exercised directly by `LimeCurlProbe` with the Lime cURL define. See the [Lime HashLink HTTP run](logs/http-hl-loopback.log) and [Lime C++ HTTP run](logs/http-cpp-loopback.log).

## Lime 8.4.0-rc.1 HashLink sweep

All 188 classes were attempted using the same isolated project and generated launcher method as 2a3c8200. No commands timed out. The post-toolkit column is recorded in the [cumulative class table](../proof-lime84-precffi/classes.tsv), and the [class movement table](class-movement.tsv) compares the two heads directly.

| Metric | 2a3c8200 | 71dcf77f |
| --- | ---: | ---: |
| Classes built and reporting completion | 114 | 121 |
| Class build failures | 74 | 67 |
| Classes executing at least one method | 63 | 70 |
| Classes passing all executed methods with a clean exit | 42 | 53 |
| Methods executed | 1,191 | 1,262 |
| Methods passed | 1,113 | 1,189 |
| Methods failed | 78 | 73 |
| Methods not applicable | 3 | 3 |

Seven previously unbuilt classes now build and pass all their methods. Their counts are AssetBundleTest 19/19, PackedAssetLibraryTest 22/22, HashLinkBytesTest 2/2, AudioBufferDurationTest 3/3, AudioBufferReadSamplesTest 5/5, AudioBufferStreamLoadTest 11/11, and AudioBufferTest 9/9. FutureTest improved from 32/33 to 33/33. AudioBufferDecodeTest stayed at 11/11, AudioBufferLoadTest at 5/6, and OpenGLTest at 24 passed, 12 failed, and 3 not applicable.

## Full Flight app gate

All 222 commands passed with wrapper exit 0. The tally contains the same 218 commands as the d754c732 baseline plus the two builds and two executions of LimeContextLossSmoke. Both SDL context-loss probes reported one loss and one restore through the public listeners. The desktop OpenFL URLLoader loopbacks passed on SDL and Winit under HashLink and C++. The AS3 acceptance command passed 22/22.

The [gate comparison](gate-paired.tsv) aligns each unchanged command with its prior step. See the [per-command logs](gate-steps.tsv) and the [staged HTTP bindings](http-bindings.txt) for the application-level and direct cURL probes.
