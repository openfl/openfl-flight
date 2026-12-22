# Targeted verification of 438f1f1f

Replayed the 14 delivered commits from the parcel seed and checked the result against an independent application of the aggregate diff. Both produced the [same Git tree](tested-tree.txt). The Flight desktop SDK inputs were unchanged from the prior verification, and this replay built the updated native toolkit. The local runtime had no GStreamer libraries in the loader cache and no camera device nodes. See the [environment check](environment.txt).

| Stock test sources on lime-flight | SDL HashLink | SDL hxcpp | Chromium |
| --- | --- | --- | --- |
| VideoDecoderTest | 15 pass, 1 skip | 15 pass, 1 skip | 2 pass |
| VideoSourceTest | 20 pass | 20 pass | 1 pass |
| VideoBytesTest | 6 pass, 1 fail, 9 skip | 6 pass, 1 fail, 9 skip | 3 pass |
| VideoFrameTest and VideoSourceEventTest | — | — | 14 pass |
| CameraInputTest | 17 pass | 17 pass | 18 pass |

Chromium passed all 20 video methods and 18 camera methods. The native video runs matched Builder's documented GStreamer-hidden behavior. On each runtime, the only failure was `VideoBytesTest.testTheVideoIsEmbedded` at line 86 because the embedded asset had a file path. The nine H.264/AAC skips and one VP9 skip per runtime reflect unavailable decoding.

All five Lime API compile gates passed. See the [exit codes](check-exits.tsv) and [method results](lime-methods.tsv).

Both native camera lanes also passed all 17 methods with `LIME_TEST_CAMERA=1`. They reported that there was no camera and no capture occurred.

The 27-class hxcpp regression passed all 642 assertions. Of 251 methods, 240 passed and 11 skipped. Window stacking passed. The skips cover the local X11 tools, display and window state, and OpenGL capabilities. See the [regression log](logs/lime-regression-cpp-run.log).
