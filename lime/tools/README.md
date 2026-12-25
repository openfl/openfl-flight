# Lime tools

These are the Lime 8.4.0-rc.1 CLI sources, tag `8.4.0-rc.1` (`982bb212`), the commit the vendored
Lime 8.4 tests are pinned to in [`vendored-sources.json`](../../test/harness/vendored-sources.json).
The public tool types live in [`src/lime/tools`](../src/lime/tools). The license is in
[Third-party notices](../../THIRD_PARTY_NOTICES.md).

lime-flight changes two things in them. `CommandLineTools` sends the Linux and HTML5 targets to
`platforms/FlightPlatform.hx`, which builds Flight applications in place of Lime's NDLL builds.
`lime.tools` keeps the Lime 8.3.2 public surface in the default 8.3.2 mode: its 8.4 additions carry
`@:noCompletion` there, and the three changed signatures keep their 8.3.2 form. The launcher runs the
tools in 8.4 mode.

Build the haxelib launcher from the Lime package directory by running
`haxe tools/run-flight.hxml`. Run `haxelib run lime` or put the `tools/lime`
launcher on the path. Lime 8.4 adds CrossByte, which serves `lime test html5`: the launcher
uses the crossbyte haxelib where it is installed and Haxe is 4.3 or later, as
Lime's own `RunScript` does. Without it, `lime test html5` says how to serve
the output instead.

The tools need nothing beyond the four registered libraries (2026-12-25). They
compile against lime-flight's own `src` and flighthost's, with CFFI disabled, as
Lime's tools compile against Lime's. The hxp 1.3.1 and format 3.8.0 modules they
use are carried in `support/` (MIT and BSD, see the notices). The launcher
compiles them once to Neko in `lime/.cache/tools` (ignored by git), as Lime ships
its `run.n`, and rebuilds that when a source file, Haxe or the crossbyte library
changes: a command starts in about 0.5 s, against 1.9 s when the tools were
compiled in eval on every command. `lime rebuild tools` compiles them again, as
Lime's runs its `rebuild.hxml`; `lime rebuild linux` (and `hl`) builds Flight's
desktop package again through flighthost (`host/scripts/flight-native.mjs
--rebuild`), and `lime rebuild html5` reports there is no native library to
rebuild. After editing `FlightRunScript.hx`, run `haxe tools/run-flight.hxml`
for `run.n`; flighthost's `run.n` (`haxelib run flighthost rebuild [hl]`) builds
with `haxe run/run.hxml` in `host/`. Lime 8.4's tools tests fail the same 55 tests
either way. The application compiler gets the Flight facade and SDK through
Haxelib. Its classpath guard rejects stock Lime. The Linux packaging step
carries Flight's shared library and, for HashLink, the Flight HDLL.

Lime's own `templates` folder is not shipped: `FlightPlatform` writes its few
templates from `templates/` here. A tools feature that reads one of Lime's
templates, such as `-minify` (Closure Compiler), `-yui` or `webify`, reports
the missing template. `test/harness/lime/check-tools.sh` runs Lime 8.4's tools
tests against these tools.
