# Package, Royale and HaxeFlixel verification for c06785f2

The isolated test tree was reconstructed from the original head parcel for `c584faa0`. The corrected parcel for `c06785f2` carried the same squashed diff (SHA-256 `16878983519e417383fab4ec28b49c5a53ca623015d6e7d71b8856c023efa92d`). Reconstructing the corrected tree against its new seed produced identical tracked content outside `evidence/`.

## npm and Royale

- The standard npm build passed the restored 170,000-byte ByteArray budget. ByteArray was 148,422 minified bytes and 39,914 gzip bytes. Geometry was 30,723 minified bytes and 7,310 gzip bytes. See [bundle sizes](npm-bytes.tsv).
- The npm ESM matrix matched B-9 at 570/572 assertions and 21/32 successful project builds. No named case changed status. The matrix command exited 1 with the existing failures. See [paired matrix](npm-esm-paired.tsv) and [case-status changes](npm-esm-case-delta.tsv).
- The 1,246,444-byte packaged SWC built successfully, and the basic Royale SWC JSModule retention and minified browser consumer passed. The full `--flash-aliases` gate passed the AS3 `is` and JavaScript `instanceof` guards before failing at `GraphicsPath numeric coordinates`. Replaying the full gate on pre-B-5 `1b88c548` reproduced the same failure, so the conditional bisect stopped at the baseline. See [head log](royale-aliases.log), [baseline log](1b88c548-aliases.log) and [SWC checksum](openfl-swc.sha256).
- Paired AS3 and Starling acceptance passed 23/23 on Flight and 17/23 with the npm reference. Starling reached its main menu after asset loading. See [acceptance rows](as3-starling.tsv).

## HaxeFlixel

- Stock Linux SDL HashLink `BlendModes` passed both runtimes and artwork under the restored Flash criterion. The checked difference was 0.04% and the raw full-frame difference was 22.05%. The replay reused the native SDK from the earlier gate because the native sources, Flight pin and SDK build inputs were unchanged. See [native result](stock-openfl-hl-single.json).
- In isolated default Chromium runs, reference and candidate passed for all three demos. Artwork passed for [FlxSound](FlxSound.json) at 0.44% and [FlxPexParser](FlxPexParser.json) at 1.64%. [FlxTrailArea](FlxTrailArea.json) exceeded the 2% threshold at 3.04%. Its earlier isolated replay was 1.50%.
- Stock Chromium launched all 43 demos successfully on both reference and candidate. Artwork passed 42/43, up from 37/43 in the prior stock run. All six previous artwork misses passed. FlxPexParser was the only current artwork miss at 2.06% against the 2% limit. See [paired rows](stock-openfl-web-paired.tsv) and [raw metrics](stock-openfl-web.tsv).
