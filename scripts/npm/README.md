# OpenFL 9.5.2 npm compatibility subset

Use Node 22 and Haxe 4.3.7. Prepare the pinned Flight-hx checkout with
`npm ci` and `npm run rehydrate`. Extract the published OpenFL 9.5.2 npm
archive into a separate directory, with its `package.json` at the root.

```sh
node scripts/npm/build.mjs /path/to/flight-hx /path/to/extracted/openfl-9.5.2
node scripts/npm/smoke.cjs build/npm/openfl
export ROYALE_HOME=/path/to/royale-asjs
node scripts/npm/build-swc.mjs build/npm/openfl
node scripts/npm/check-royale.mjs build/npm/openfl
(cd build/npm/openfl && npm pack)
```

The artifact uses the `openfl` package name for local compatibility testing.
It includes the normal `dist/openfl.js` and `dist/openfl.min.js` names,
CommonJS barrels and class modules under `lib/openfl`, and original
OpenFL 9.5.2 declarations for the exported subset. CommonJS root and deep module
imports share the same constructors. The browser bundles initialize the
`openfl` global. Haxe compiles the classes with `openfljs`, which retains
JavaScript property accessors. The smoke covers JavaScript subclassing and
the callable superclass constructor used by Royale-generated code.

Runtime exports cover Vector, two- and three-dimensional geometry, standalone
event types and dispatch, Timer, AssetManifest, Font and its enums, ByteArray, and ByteArray's
encoding, compression, and endianness constants. ByteArray supports AMF0,
AMF3, and LZMA in both CommonJS and browser bundles. `ByteArray.loadFromFile`
and `AssetManifest.loadFromFile` report URL loading progress and errors through
the returned Future. The SWC build uses Royale 0.9.12 and the shipped
AS3 declarations for the same subset.

## Royale acceptance

The SDK needs compile-time Flash-compatible AS3 signatures and a mapping from
the generated JavaScript to the replacement OpenFL runtime. Validate that
mapping with the SDK's actual Royale configuration, including property
access, superclass initialization, and constructor identity across imports.
The subset builds `dist/openfl.swc`. A standalone Royale 0.9.12 consumer
compiled an AS3 class extending `openfl.geom.Point` with the SWC on its
external-library path. Chromium executed the generated subclass using
Royale's Closure bootstrap and the local `dist/openfl.js` bundle. The
SDK-specific linking and runtime check, the rest of the public modules and
the unmodified Starling 2.8 run are pending.

## ESM and CommonJS identity

Use `openfl/lib-esm/openfl/index.js`, package barrels, or deep paths such as
`openfl/lib-esm/openfl/geom/Point.js`. They all re-export the same ESM classes.
The `dist/geom.mjs` and `dist/byte-array.mjs` paths also use those ESM classes.
The CommonJS deep modules and npm main share the CommonJS constructors.

The published 9.5.2 tarball references two AssetLibrary files in `sideEffects`
and omits `lib-esm/`. The openfl-js generator produces separate CommonJS and
ESM implementation trees, and the published UMD main and deep CommonJS
Point have distinct constructors. The Flight package follows the reference's
separation of entry styles and uses distinct ESM and CommonJS constructors.

Point, Matrix, and Rectangle use a dedicated ESM compilation. Matrix3D and
ByteArray's AMF codec share the ESM core compilation so both use the same
`Vector` as the ESM barrel. The consumer build checks that each narrow entry
retains only its expected runtime module. The esbuild metafiles in
`bundle-report.json` also check for Lime inputs. Font has a separate ESM build that uses the core
ByteArray for file loads. Input and audio each have an ESM build that reuses
the core event constructors. Point and ByteArray consumers omit Font, input,
and audio code.

| ESM consumer | Minified bytes | Gzip bytes |
| --- | ---: | ---: |
| Point from geometry barrel | 35,636 | 8,502 |
| ByteArray deep import | 164,613 | 44,195 |
| Point and ByteArray | 200,797 | 52,460 |

The build caps the Point consumer at 40,000 minified bytes and 10,000 gzipped
bytes and the ByteArray consumer at 170,000 minified bytes and 46,000
gzipped bytes as display APIs are added. The combined entry retains both compilations
and their Haxe helpers. The build writes full UMD and consumer measurements
to `bundle-report.json`.

## Published package and AS3 comparison

```sh
node scripts/npm/audit-package.mjs /path/to/reference/package /path/to/packed/candidate package-audit.json
node scripts/npm/check-as3-samples.mjs /path/to/openfl-samples-as3 /path/to/generator-openfl /path/to/packed/candidate build/as3-acceptance --reference=/path/to/reference/package
```

The audit lists every file and SWC entry and compares manifest fields.
The candidate distributes the implemented subset of deep modules and
declarations, so the rest of the public runtime, reference CLI and build
tools, and reference dependency metadata are still package parity gaps.
The bundle ships linked source maps and gzip and Brotli variants.
The SWC build uses the reference `compc -keep-as3-metadata=JSModule`
options and copies reference AS3 externs. The compiler catalog records
metadata retention. The shipped reference externs do not declare per-class
`JSModule` annotations.

The sample runner reads the upstream `asconfig.json` settings, points them
at the candidate SWC, and checks Chromium canvas startup after compilation.
Pass `--reference` to record the published 9.5.2 outcome and diagnostic
alongside each candidate result.
Install project dependencies such as Actuate in the sample checkout before
running it. Browser tests on the published package additionally need pako
and howler there. The Flight package passes 6 of 22 projects. The
required gate runs BunnyMark, DisplayingABitmap, DrawingShapes,
CreatingAMainLoop, CreatingCustomEvents, and the AS3 generator template,
alongside the standalone Royale ByteArray consumer.

The remaining projects depend on additional APIs, including asset loading
and media, or hit compiler or browser startup errors. The published package
passed 15 of 22 projects in the comparison. Its three Stage3D examples hit
Royale Vector type errors, UsingSWFAssets failed compilation, and
HerokuShaders, PiratePig, and PlayingSound failed browser startup.
