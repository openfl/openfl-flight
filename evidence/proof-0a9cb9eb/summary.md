# Verification of 0a9cb9eb

Review superseded 744eb32f while its full gate was underway. I finished that gate before starting a fresh SDK build from the exact 0a9cb9eb commit, which adds the SDL transparent-window patch. See the [tested tree and patch hashes](tested-tree.txt).

The [text](text-selector.txt) and [27-class regression](regression-selector.txt) selectors came from the tested README. Review requested separate [WindowCompositorTest and WindowTest](window-selector.txt) results. This workspace lacks xprop. Review directed me to report the local skip traces and retain Builder's stated 71/71 run as separate evidence for the X11 property checks.
