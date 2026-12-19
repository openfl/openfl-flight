# Verification of review head a76fc748

The review parcel was reconstructed in a detached worktree. The `native/`, `host/native/`, and vendored toolkit trees matched 48895be5. Both SDK binary hashes and the reused toolkit archive were checked. The cold build used separate empty toolkit and hxcpp caches. See the [tested tree and binary provenance](tested-tree.txt).

## Vendored transport linkage

The cold C++ NativeURLLoaderLoopback build exited 0 in **286.141 seconds** while other verification lanes were active. The same application built for HashLink in 43.344 seconds. Both the HashLink app's cURL binding and the C++ executable passed `ldd` and ELF dynamic-entry checks without a dependency on system `libcurl.so`. See [build timings](cold-timing.tsv), [HashLink linkage](logs/cold-hl-ldd.log), and [C++ linkage](logs/cold-cpp-ldd.log).

The cold-build URLLoader binaries also passed their normal loopback on SDL and Winit under both runtimes. Their execution logs are recorded with the linkage logs.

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

## Full gate and vendored cURL wire comparison

The first per-command run passed 226 of 228 commands. The wrapper exited 0. Steps 191 and 209 stopped before running the HashLink wire probe because its gzip fixture requires `fmt.hdll`. The first retry added the cached module directory and still failed because the module's TurboJPEG and Vorbis dependencies were unavailable to the loader. Both steps passed when rerun with the same binaries and arguments plus the cached HashLink module and dependency directories. The original results and all retry logs are preserved.

The expanded nine-case wire probe passed on SDL and Winit under both runtimes after those retries. C++ passed both runs on the first attempt. The ordinary NativeURLLoaderLoopback passed on all four backend and runtime combinations during the full gate. AS3 acceptance passed 22/22.

See the [gate status table](gate-steps.tsv), [comparison with the 48895be5 gate](gate-paired.tsv), [HashLink retries](wire-hl-retries.tsv), and [wire-probe log index](wire-probe/steps.tsv).
