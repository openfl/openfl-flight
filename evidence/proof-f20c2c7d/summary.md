# Milestone verification of f20c2c7d

Replayed the 33 delivered commits in a detached worktree. An independent application of the aggregate patch produced the same Git tree. [Tree provenance](tested-tree.txt)

All five carried Flight patches applied cleanly, including the new window-without-renderer patch. The desktop SDK was rebuilt offline with those patches. [Flight patch checks](logs/source-patches.log)

The Vulkan smoke uses the installed Mesa lavapipe software ICD. No sound device node was present, so microphone tests use the no-device paths.

The 65 browser gate commands passed before the native gate. In focused Chromium unit runs, audio input passed 14/14, VideoBytes passed 3/3, ResourceLeak passed its one browser method and WebView passed 2/2. Chromium completed the WebView assertions before its runner reported a profile-directory cleanup error. [Browser gate commands](gate-steps.tsv) [Unit results](lime-summary.tsv)

## Vulkan and compatibility

All four stock Vulkan smoke runs passed using the lavapipe ICD, covering SDL and Winit on HashLink and hxcpp. They reported a Vulkan mailbox swapchain, concurrent device isolation, and the expected skips for hardware frame pacing and renderer fault injection. The first build used lime-flight's default 8.3.2 API label. The passing build set the 8.4 label in the scratch project while keeping the smoke sources intact. A separate hxcpp Linux Flixel build emitted the Vulkan define by default. [Vulkan device](logs/vulkan-info.log) [hxcpp Winit smoke](logs/vulkan-cpp-winit-run.log) [Default hxcpp Vulkan link](logs/hxcpp-vulkan-default-link.log)

The compatibility catalog passed 128/128 on HashLink and hxcpp. Chromium reported 108 passes, zero failures and 20 expected blocks. [Chromium catalog](catalog-browser.json)

## Audio input

AudioInputTest, AudioInputOptionsTest and ALCCaptureTest passed all 17 applicable native methods and all 54 assertions per runtime along the no-device path. Chromium passed 14/14 methods. The ordinary hxcpp audio-input build did not request Vulkan and still compiled the Vulkan sources. The linked executable contained the Vulkan symbols. [Audio method results](lime-methods.tsv) [Default Vulkan compilation and symbols](logs/hxcpp-vulkan-default-link.log)

## Resource leak coverage

Both native runs accounted for all 21 methods with 15 passes, six environment skips, zero failures and 29 passing assertions. Chromium passed its only applicable method. The no-device and unavailable backend paths are marked in the [method results](lime-methods.tsv).

## Flight-app gate, npm and AS3

The gate ran all 235 commands, with 234 first-pass successes. All 65 browser gate commands passed. SDL HashLink clipboard initially missed the external replacement. One focused retry reproduced it and the subsequent npm-stage replay passed. Expanded npm passed every check. Standard AS3 passed 22/22 and expanded AS3 passed 23/23 including Starling. [Gate command table](gate-steps.tsv) [Successful clipboard replay](logs/clipboard-sdl-hl-replay.log) [Expanded AS3](logs/as3-starling.log)

## Native suites and Lime

NativeWindow, Stage3D resources, mask, display, and Scale9 passed. Display passed 30/30 per native runtime, and all 20 Scale9 fixture runs passed. Mouse lock and drag passed in four runtime and backend combinations with `LC_ALL=C`. The supplemental UTF-8 mouse check reproduced the known xdotool window-name lookup miss.

The 27-class regression recorded 240 passes and 11 skips per runtime. Text passed all 1,161 assertions per runtime. Both curl lanes passed on the first attempt, so no retry was needed under the three-attempt rule. Native VideoBytes passed the embedded asset assertion and skipped nine decoder-dependent methods per runtime. FrameLoop reproduced the four known pacing failures per runtime, with 33 passes and three environment skips. The legacy and supplemental storage checks matched the prior local patterns, including the overlay root-volume assertion. [Lime results](lime-summary.tsv)

## Flixel browser

Both modes reached 43/43 after focused capture replays. The first stock-OpenFL sweep hit a reference timeout in FlxPieDial. The first OpenFL Flight sweep hit candidate timeouts in Transitions and FlxPieDial. FlxPieDial passed both sides on its third focused OpenFL Flight attempt, with a 0.28% artwork difference.

All four named controls passed on reference and candidate in both modes. BlendModes measured 0.45% checked difference in each. FlxBitmapText measured 0.44% in each. MosaicEffect measured 0.11% in stock OpenFL and 0.00% in OpenFL Flight. BlendModeShaders measured 0.00% in each. FlxSpriteFilters remained the one documented artwork divergence in each browser lane. [Control results](flixel-browser-controls.tsv)

## Native Flixel

Both HashLink modes passed all 43 demos each on SDL and Winit with FlxSpriteFilters as the single known artwork divergence per lane. The C++ sweeps are divided into the first 22 demos and the last 21. Their result logs and captures are retained. Only disposable build products from the current test runs were released to preserve disk space.

Review rebased the milestone to 4bf734b5. The two delivered aggregate diffs matched byte for byte. Results retain the f20c2c7d evidence label.

## Disk-space interruption

The native hxcpp Flixel sweep recorded 106 passing results out of 172 scheduled mode/backend/demo combinations before the disk guard stopped the four runners. None of those completed results had an unexpected artwork mismatch. After releasing completed temporary outputs from this run, a restart for the missing demos stopped again during setup, with about 1.1 GiB free. The remaining 66 combinations are unverified. The prior accepted milestone's generated outputs and committed evidence remain available. [Disk guard log](logs/flixel-disk-guard.log) [Recorded lane totals](flixel-summary.tsv)

The SDK, five Flight patch checks, Vulkan, audio input, ResourceLeak, gate with clipboard replay, npm/AS3, compatibility, native suites, Lime, browser Flixel, and native HashLink Flixel are complete.
