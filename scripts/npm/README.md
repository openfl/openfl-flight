# OpenFL 9.5.2 npm compatibility subset

Use Node 22 and Haxe 4.3.7. Prepare the pinned Flight-hx checkout with
`npm ci` and `npm run rehydrate`. Extract the published OpenFL 9.5.2 npm
archive into a separate directory, with its `package.json` at the root.

```sh
node scripts/npm/build.mjs /path/to/flight-hx /path/to/extracted/openfl-9.5.2
node scripts/npm/smoke.cjs build/npm/openfl
ROYALE_HOME=/path/to/royale-asjs node scripts/npm/build-swc.mjs build/npm/openfl
(cd build/npm/openfl && npm pack)
```

The artifact uses the `openfl` package name for local compatibility testing.
It includes the normal `dist/openfl.js` and `dist/openfl.min.js` names,
CommonJS barrels and class modules under `lib/openfl`, and original
OpenFL 9.5.2 declarations for the exported subset. Root and deep module
imports share the same constructors. The browser bundles initialize the
`openfl` global. Haxe compiles the classes with `openfljs`, which retains
JavaScript property accessors. The smoke covers JavaScript subclassing and
the callable superclass constructor used by Royale-generated code.

Runtime exports cover Vector, two- and three-dimensional geometry, standalone
event types and dispatch, Timer, AssetManifest, ByteArray, and ByteArray's
encoding, compression, and endianness constants. ByteArray supports AMF0,
AMF3, and LZMA in both CommonJS and browser bundles. `ByteArray.loadFromFile`
and `AssetManifest.loadFromFile` report URL loading progress and errors through
the returned Future. The optional SWC build uses Royale 0.9.12 and the shipped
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

## Standalone ESM builds and bundle measurements

For consumers that only need geometry or ByteArray, the package includes
`openfl/dist/geom.mjs` and `openfl/dist/byte-array.mjs`. Each is compiled
with Haxe full DCE and linked by Flight's esbuild bundler. Import from these
entries in a standalone consumer. The CommonJS and global bundle are a
separate compatibility runtime with their own class instances.

```js
import { Point } from 'openfl/dist/geom.mjs';
import { ByteArray } from 'openfl/dist/byte-array.mjs';
```

The build rejects Lime inputs in the esbuild metafiles and saves them with
measured minified and gzip sizes in `bundle-report.json` in the build output.
The published compatibility archive contains the JavaScript and declarations.
