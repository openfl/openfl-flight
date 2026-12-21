# Verification of 744eb32f

The candidate was reconstructed from Review's parcel on its declared seed. The cached SDL source crate matched the checksum pinned by the patch manifest. See the [tested tree and crate hash](tested-tree.txt). The [text selector](text-selector.txt) and [regression selector](regression-selector.txt) came directly from the tested README.

## Desktop SDK and source patch check

The Linux64 desktop SDK rebuilt offline with stock Stage3D enabled and exit 0. The independent source checker exited 0 and reported `PASS crate patch native/desktop-window/sdl3-src-wm-name.patch @ sdl3-src 3.4.22`. See the [SDK build log](logs/sdk-build.log), [SDK manifest](sdk-Linux64.json), and [source check](logs/source-patches-launch.log).
