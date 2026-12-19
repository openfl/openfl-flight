# Verification of review head f1417c50

The review parcel was reconstructed in an isolated checkout. The two HaxeFlixel Chromium catalogs ran concurrently in separate Xvfb displays, using the same batch launchers as the previous proof. SDL HashLink reused the pinned SDK because the native C sources, Flight pin and SDK build inputs matched the earlier verified checkout.

## OpenFL suites paired with B-9

| Edition | Lane | Projects built | B-9 paired cases | Current paired cases |
| --- | --- | ---: | ---: | ---: |
| 9.5.2 | Chromium | 31/32 | 962/962 | 962/962 |
| 9.5.2 | SDL HashLink | 31/32 | 985/985 | 985/985 |
| 9.6.0-dev | Chromium | 32/34 | 1199/1248 | 1200/1246 |
| 9.6.0-dev | SDL HashLink | 31/34 | 1219/1271 | 1220/1269 |

Build counts and failed projects matched B-9. In both 9.6 lanes, the off-stage loader-info case changed from failure to pass. The two child-domain cases remain raw failures and are now counted as expected divergences. The 9.6 Input build failure persists on both lanes, and the MultiWindow build failure persists on SDL HashLink. All four suite commands exited 1. See the [paired suite matrix](suite-paired.tsv) and [case changes](suite-case-delta.tsv).

The [JS browser harness](js-harness-paired.tsv) matched the previous run with 106 passes, zero failures, and the same 20 blocked scenarios. The command exited 1 because the runner counts blocked scenarios in its exit status.

## HaxeFlixel Chromium

Both catalogs passed 43/43 across reference launch, candidate launch and artwork. Stock OpenFL cleared the three previous misses. SplitScreen passed at 1.16%, FlxInputText at 0.13%, and FlxPexParser at 0.00%. The frame-clock FlxTrailArea remained passing at 0.22% in stock and 1.50% in openfl-flight. See the [stock comparison](stock-openfl-web-paired.tsv), [openfl-flight comparison](openfl-flight-web-paired.tsv) and corresponding captures.
