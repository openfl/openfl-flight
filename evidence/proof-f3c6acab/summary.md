# Verification of f3c6acab

The candidate was reconstructed from Review's parcel on its declared seed. It retains the verified Flight-hx dfbafe0a and Flight 524eb196 source pins and adds the SDL gamepad-vanished patch to the desktop build. See the [tested tree and patch hash](tested-tree.txt).

Review supplied the [exact 27-class selector](regression-selector.txt). It adds ApplicationBackgroundTest, UserDirectoryTest, WindowDisplayTest, and GamepadTest to the 23 classes in the candidate README. Review also authorized the xdotool driver under LC_ALL=C for this run. The locale change makes SDL's window title discoverable to xdotool and allows the driver to send the motion events.

The fresh Linux64 desktop SDK build used the verified existing Flight pins and the new gamepad patch. It ran offline with stock Stage3D enabled and exited 0. See the [SDK manifest](sdk-Linux64.json) and [build log](logs/sdk-build.log).

## Full gate

All 228 commands returned 0 and the wrapper exited 0. The HashLink clipboard probe at step 165 passed on its first execution. All six URLLoader wire commands passed. npm, SWC, Royale and standard AS3 acceptance (22/22) also passed. See the [per-command log index](gate-steps.tsv) and [AS3 results](gate-steps/228-L280.log).

The SDK and gate output shared one bind mount, and the Stage3D runtime files were confirmed to be hardlinks to the SDK copy. I preserved the logs before clearing the gate output. The [allocated-byte measurement](gate-output-allocated-bytes.txt) includes any blocks shared with the SDK.

## Mouse lock

All four combinations of SDL, Winit, HashLink and hxcpp passed the plain mouse-lock probe with exit 0. Per Review's follow-up, the local driver used LC_ALL=C and xdotool for window discovery. The movement and verification commands remained those in the repository driver. The SDL hxcpp lane emitted the expected relative-motion success marker. See the [SDL hxcpp log](logs/mouse-cpp-sdl.log) and [all exit codes](check-exits.tsv).

## 27-class Lime regression

HashLink and hxcpp each reported all 251 enabled methods with 239 passes, one failing method, and 11 environmental skips. Both first methods belonged to classes other than GamepadTest. Every reported GamepadTest case passed, including the vanished-device case. HashLink recorded 639 passing assertions and hxcpp recorded 640, matching Builder's success counts. The stacking case contributed two assertion failures on each runtime. Four compositor methods emitted the missing-xprop trace. See the [Lime totals](lime-summary.tsv) and [per-method outcomes](lime-methods.tsv).

## Proxy-free curl

HashLink returned exit 0 with 319 passing assertions, zero failures, and three skipped methods. hxcpp returned exit 0 with 313 passing assertions, zero failures, and three skipped methods after the two documented stock-failing exclusions. The same hxcpp executable reported 311 passing assertions and zero failures on an isolated proxy-free rerun. All 50 reported methods had identical outcomes in both hxcpp runs. See the [HashLink report](logs/lime-curl-hl-run.log), [hxcpp report](logs/lime-curl-cpp-run.log), and [hxcpp rerun](logs/curl-cpp-replay.log).
