# Verification of review head 4dadb6ed

## Lime 8.4 stock-log comparison

Both fresh stock suites reported completion. The full candidate builds encountered existing Lime 8.4 API gaps, including frame options and media types. The paired recovery ran every class with a candidate result in the last documented matrix plus ImagePixelTest. It selected tests against the new stock logs using the checked-in stock-log flow.

| Lane | Previously passing / reported | Currently passing / reported | ImagePixelTest |
| --- | ---: | ---: | ---: |
| HashLink | 852/913 | 913/970 | 57/57 |
| Chromium | 700/769 | 765/830 | 61/61 |

All changed class counts are in the [Lime class comparison](lime-class-delta.tsv). On HashLink, ImageAllocationTest improved from 0/3 to 1/3 and ImageCopyTest from 35/48 to 38/48. On Chromium, ImageCopyTest improved from 35/48 to 38/48 and FontTest from 3/4 to 4/4. ImagePixelTest had no candidate results in the previous matrix. All other covered class counts matched.

HashLink needed two libraries absent from the environment. The run built libturbojpeg and libvorbisfile locally from cached HashLink sources, leaving the pinned Lime runtime intact. The final candidate replay set HashLink's executable environment explicitly so child-process tests launched HashLink. Initial launcher failures were retained in the logs.

## OpenFL suites

- The full stock OpenFL over lime-flight Chromium suite matched the previous 964/964 paired result. It built 31/32 projects, with the same Functional build failure.
- The 9.6 SDL HashLink suite built 33/34 projects and passed all 1,265 applicable paired cases. Input passed 45/45 with one not-applicable private keyboard case. MultiWindow reported all three cases as not applicable and emitted a raw nonzero runtime status for its filtered suite. The Functional build failure persists.
- See the [paired suites](suite-paired.tsv), [case-status changes](suite-case-delta.tsv), and individual project logs.

## Stock Chromium HaxeFlixel

All 43 demos launched on both sides and 42 passed artwork parity. FlxSpriteFilters was the sole artwork miss at 2.61% against the 2% limit, compared with 0.72% on the previous head. It reproduced at the identical 2.607421875% in an isolated replay. FlxPexParser remained at 0.00%. See the [full batch comparison](stock-openfl-web-paired.tsv) and [isolated result](isolated-FlxSpriteFilters/result.json).
