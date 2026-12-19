# Verification of review head 74bfde23

The review head was reconstructed in a detached workspace. The per-command gate used the same 218-command instrumentation as the 207/218 baseline. The corrected gate paths point directly into `openfl/assets`. The gate and HaxeFlixel catalogs ran with the cached pinned Flight inputs and separate Xvfb displays.

- JS reported 107 passed, zero failed, and 20 blocked. The only named status change was the new `filters/strength` pass. HashLink SDL passed all three filters scenarios. See the [JS delta](js-case-delta.tsv) and [HashLink filters log](logs/native-filters-hl-sdl.log).
- Stock OpenFL over lime-flight Chromium matched 964/964. The 9.6 Chromium Graphics project matched 62/62 with eight internals cases excluded. See the [paired suite table](suite-paired.tsv).

## HaxeFlixel Chromium

With the pinned Lime 8.4.0-rc.1 reference, both catalogs launched all 43 demos on each side and exited 0. Stock and openfl-flight each reported 42 artwork passes and one known divergence. FlxSpriteFilters measured 2.61% in stock under its 3% bound and 3.15% in openfl-flight under its 4% bound. The per-demo results and relevant captures are recorded for both [stock](stock-openfl-web.tsv) and [openfl-flight](openfl-flight-web.tsv).

## Per-command Flight app gate

214 of 218 commands passed, up from 207 of 218. Seven commands recovered: the RenderEvent probe (step 39), four native image-codec commands (97–100), and both portable-draw nearest comparisons (116–117). The gate wrapper exited 0 after continuing through all four command failures.

- Steps 107 and 108 still report a transparent BevelFilter corner (`00000000` versus expected `0E371200`). The center matched `FFFFFFFF`.
- Steps 140 and 141 fail the SDL public-stage filter-recipe predicate on HashLink and C++. Both passed the blur-extent check with `0000FF:0000FF:0F0F2D:1`. The zero-blur shadow sample at (128, 105) was background gray (`111111`), and the bevel samples at (157, 107) and (164, 107) were both red (`FF0000`). The two Winit public-stage commands passed.

See the [baseline comparison](gate-paired.tsv), [failure diagnostics](gate-failures.tsv), and [per-command log index](gate-steps.tsv).
