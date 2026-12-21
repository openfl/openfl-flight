# Verification of f3c6acab

The candidate was reconstructed from Review's parcel on its declared seed. It retains the verified Flight-hx dfbafe0a and Flight 524eb196 source pins and adds the SDL gamepad-vanished patch to the desktop build. See the [tested tree and patch hash](tested-tree.txt).

Review supplied the [exact 27-class selector](regression-selector.txt). It adds ApplicationBackgroundTest, UserDirectoryTest, WindowDisplayTest, and GamepadTest to the 23 classes in the candidate README. Review also authorized the xdotool driver under LC_ALL=C for this run. The locale change makes SDL's window title discoverable to xdotool and allows the driver to send the motion events.

The fresh Linux64 desktop SDK build used the verified existing Flight pins and the new gamepad patch. It ran offline with stock Stage3D enabled and exited 0. See the [SDK manifest](sdk-Linux64.json) and [build log](logs/sdk-build.log).

## Full gate

All 228 commands returned 0 and the wrapper exited 0. The HashLink clipboard probe at step 165 passed on its first execution. All six URLLoader wire commands passed. npm, SWC, Royale and standard AS3 acceptance (22/22) also passed. See the [per-command log index](gate-steps.tsv) and [AS3 results](gate-steps/228-L280.log).

The SDK and gate output shared one bind mount, and the Stage3D runtime files were confirmed to be hardlinks to the SDK copy. I preserved the logs before clearing the gate output. The [allocated-byte measurement](gate-output-allocated-bytes.txt) includes any blocks shared with the SDK.
