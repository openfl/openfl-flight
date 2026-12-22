# Full re-pin verification at 6c5ebe6f

The 33 delivered commits were applied to the parcel seed. An independent application of the aggregate diff yielded the same Git tree. See [tree provenance](tested-tree.txt).

Flight-hx 5cc4ac98 and Flight bb3653c7 were fetched from their GitHub origins by full commit ID. See [pinned commits and trees](pins.tsv). Locked Cargo dependencies were prepared before the offline SDK build.

The serial matrix adds the full compatibility catalog on HashLink, hxcpp and Chromium, plus the Lime StorageVolume and SecureStorage selectors on HashLink and hxcpp. Result logs will be stored alongside this report.

## SDK and source patches

The fresh Linux64 desktop SDK built offline with stock Stage3D enabled and exited 0. The independent checker reported four source patch passes at bb3653c7 for the web pointer, Flight canvas, SDL drop events, and bindgen pointer patches. See the [SDK manifest](sdk-Linux64.json) and [patch check](logs/source-patches-launch.log).
