# Compile time: two flight-hx proposals

Two changes to flight-hx that would make every Haxe compile against it faster.
Both are proposals only: lime-flight needs neither, and the user decides whether
to take them upstream. The costs below come from profiling the Lime README
project (`lime create openfl:project`) with lime-flight on Linux, warm, using
`haxe --times -D macro-times -D eval-times` (2026-12-31). The pin is
flight-hx 0.8.0 (`daaf753c`), with the Flight package lime builds for it.

| Build | lime-flight now | Stock Lime 8.4.0 + OpenFL 9.6.0 |
| --- | --- | --- |
| HashLink, whole Haxe compile | 16.0 s | 4.6 s |
| hxcpp, Haxe step only | 14.5 s | 6.1 s |

About 7 s of each of ours is the first proposal.

## 1. Don't hash the artifacts again on every compile

**Where.** `lib/flight_hx/Native.hx`, the `Context.onAfterGenerate` callback
that validates the selected binary package.

**Cost.** On every compile it runs `haxe.crypto.Sha256` over
`generated/externs/provenance.json` (1.7 MB), to compare it with the manifest's
`externProvenanceSha256`, and over each `.h` entry in the manifest, of which
`flight_ffi.h` is 4.3 MB. Haxe's macro interpreter hashes about a megabyte a
second:

| File | Size | SHA-256 in the macro interpreter |
| --- | --- | --- |
| `provenance.json` | 1,718,474 bytes | 2.0 s |
| `flight_ffi.h` | 4,307,850 bytes | 4.7 s |

With `-D eval-times`, `Sha256.doEncode` and `bytes2blks` took 7.3 s of a 16.0 s
HashLink compile and 7.3 s of the hxcpp one. The files are the same on every
compile.

**Fix, either of:**

- Remember each digest by path, size and modification time, for example in a
  small JSON file beside the manifest or in the user's cache, and hash a file
  again only when its size or time changed. lime-flight does this for its own
  native cache keys (`lime/src/lime/_internal/flight/FileDigest.hx`); it took
  16 s out of our compile. The content hash stays the truth: any change to
  size or time hashes the file again.
- Have the package producer record the digests it already computes, and have
  the check compare sizes and those recorded digests, hashing only when a size
  differs. The manifest already carries each file's `size` and `sha256`; the
  provenance comparison could use a recorded digest of `provenance.json`
  instead of hashing it.

Either keeps the check's purpose: a build against a changed or mismatched
binary still stops with the same error.

**Saving.** About 7 s on every HashLink and hxcpp compile.

## 2. Split `flight.nativeapi` into smaller modules

**Where.** The generated `generated/externs/flight/nativeapi/` modules.

**Cost.** Haxe parses and types a whole module when any type in it is used.
The nativeapi modules are grouped by verb, so they are very large:

| Module | Size |
| --- | --- |
| `NativeGet.hx` | 6.5 MB |
| `NativeSet.hx` | 4.2 MB |
| `Handles.hx` | 2.4 MB |
| `NativeCreate.hx` | 1.3 MB |
| `NativeFree.hx` | 1.0 MB |
| the other 10 used here | 0.6 MB together |

A program that calls one function in `NativeGet` and one in `NativeSet` takes
7.4 s to compile for HashLink (4.4 s typing, 1.0 s parsing), against 0.16 s for
an empty program. lime-flight's openfl called 93 nativeapi functions, which put
15 modules (16 MB) into every compile.

lime-flight now declares those 93 functions itself
(`openfl/src/openfl/_internal/flight/FlightNative.hx`, copied from flight-hx's
declarations and held to them and to `flight_ffi.h` by
`scripts/check-flight-native-externs.mjs`). That took 5.9 s off the HashLink
compile (21.9 s to 16.0 s) and 7.7 s off the hxcpp Haxe step (22.2 s to
14.5 s). A split upstream would give every flight-hx user the same saving
without copying declarations.

**Fix.** Generate smaller modules, so a caller pays only for the area it uses,
for example:

- one module per Flight package or C prefix group, such as
  `flight.nativeapi.wgpu.NativeWgpuCustomDraw`, instead of one per verb;
- the handle wrappers split the same way, or one module per handle type,
  rather than a single `Handles.hx`.

Keeping the current modules as thin re-exports (`typedef` and `inline`
forwarders) would keep existing callers compiling, though a caller of those
would still parse them.

**Saving.** For a caller like ours, about 6 to 8 s on each compile. The exact
figure depends on how many modules a caller reaches after the split.
