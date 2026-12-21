# Verification of 0a9cb9eb

Review superseded 744eb32f while its full gate was underway. I finished that gate before starting a fresh SDK build from the exact 0a9cb9eb commit, which adds the SDL transparent-window patch. See the [tested tree and patch hashes](tested-tree.txt).

The [text](text-selector.txt) and [27-class regression](regression-selector.txt) selectors came from the tested README. Review requested separate [WindowCompositorTest and WindowTest](window-selector.txt) results. This workspace lacks xprop. Review directed me to report the local skip traces and retain Builder's stated 71/71 run as separate evidence for the X11 property checks.

## SDK and patch verification

The new Linux64 desktop SDK rebuilt offline with stock Stage3D enabled and exit 0. The independent source patch check exited 0. It reported PASS for both `native/desktop-window/sdl-transparent-window.patch` and the `sdl3-src-wm-name.patch` crate patch against sdl3-src 3.4.22. See the [build log](logs/sdk-build.log), [SDK manifest](sdk-Linux64.json), and [source patch check](logs/source-patches-launch.log).

## Full gate

All 228 commands returned 0 and the wrapper exited 0. Steps 106–117 passed on the first run without the reported NativeToolkit mount-sync error. Clipboard step 165 and all six URLLoader wire commands passed. npm, SWC, Royale and standard AS3 acceptance (22/22) passed. See the [per-command results](gate-steps.tsv) and [AS3 acceptance log](gate-steps/228-L280.log). The gate output was cleared after preserving its logs.
