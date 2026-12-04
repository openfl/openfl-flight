# Lime tools

These are the Lime 8.3.2 CLI sources from the release pinned in
[`vendored-sources.json`](../../test/harness/vendored-sources.json).
The public tool types live in [`src/lime/tools`](../src/lime/tools). The
license is in [Third-party notices](../../THIRD_PARTY_NOTICES.md).

Build the haxelib launcher from the Lime package directory by running
`haxe tools/run-flight.hxml`. Run `haxelib run lime` or put the `tools/lime`
launcher on the path. The build-time dependencies are hxp 1.3.1 and format
3.8.0. Lime 8.3.2 CI and tools.hxml use unversioned dependencies. The selected
release archives and checksums are recorded in the source pins.

Set `LIME_TOOLS_SUPPORT` to the `src` directory of the pinned Lime 8.3.2
archive. The vendored CLI uses its pure Haxe helpers in eval, with CFFI
disabled. The application compiler gets the Flight facade and SDK through
Haxelib. Its classpath guard rejects stock Lime. The Linux packaging step
carries Flight's shared library and, for HashLink, the Flight HDLL.
