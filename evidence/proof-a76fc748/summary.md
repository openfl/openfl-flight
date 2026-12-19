# Verification of review head a76fc748

The review parcel was reconstructed in a detached worktree. The `native/`, `host/native/`, and vendored toolkit trees matched 48895be5. Both SDK binary hashes and the reused toolkit archive were checked. The cold build used separate empty toolkit and hxcpp caches. See the [tested tree and binary provenance](tested-tree.txt).

## Vendored transport linkage

The cold C++ NativeURLLoaderLoopback build exited 0 in **286.141 seconds** while other verification lanes were active. The same application built for HashLink in 43.344 seconds. Both the HashLink app's cURL binding and the C++ executable passed `ldd` and ELF dynamic-entry checks without a dependency on system `libcurl.so`. See [build timings](cold-timing.tsv), [HashLink linkage](logs/cold-hl-ldd.log), and [C++ linkage](logs/cold-cpp-ldd.log).

## Lime HashLink

FutureTest passed 33/33, CURLTest 3/3, CURLMultiTest 8/8, HTTPRequestMethodsTest 15/15, HTTPRequestRedirectTest 23/23, and HTTPRequestResponseTest 23/23. The previously failing invalid UTF-8 test now passes.

HTTPRequestTransferTest completed five independent build-and-run attempts. All five scored 22/23. The cancellation test passed in every attempt. The only failure was `testANameThatDoesNotResolveFails`, which received HTTP 403 from the sandbox proxy. The stock Lime run in this sandbox reported the same 403 for this case. See [Lime class and repetition results](lime-net.tsv) and the [stock Lime log](../proof-4dadb6ed/logs/lime-unit-stock-hl-run.log).

## OpenFL net and utils projects

| Edition | SDL HashLink net | SDL C++ net | Chromium net |
| --- | ---: | ---: | ---: |
| 9.5.2 | 33/33 | 33/33 | 27/27 |
| 9.6 | 33/33 | 33/33 | 27/27 |

The SDL net totals include Socket 8/8, URLLoader 8/8 and URLRequest 17/17. Chromium Socket matched 2/2 and the two URL projects had the same totals as SDL. The 9.6 SDL HashLink Socket build now succeeds and all eight cases pass.

The 9.6 utils project passed 83 of 88 reported cases on SDL HashLink and 86 of 91 on SDL C++. The five additional cases in each runtime were VectorTest skips, matching stock. See the [paired project table](openfl-net-paired.tsv) and the per-project results under `matrix/`.
