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
