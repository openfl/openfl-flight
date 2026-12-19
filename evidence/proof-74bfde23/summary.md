# Verification of review head 74bfde23

The review head was reconstructed in a detached workspace. The per-command gate used the same 218-command instrumentation as the 207/218 baseline. The corrected gate paths point directly into `openfl/assets`. The gate and HaxeFlixel catalogs ran with the cached pinned Flight inputs and separate Xvfb displays.

- JS reported 107 passed, zero failed, and 20 blocked. The only named status change was the new `filters/strength` pass. HashLink SDL passed all three filters scenarios. See the [JS delta](js-case-delta.tsv) and [HashLink filters log](logs/native-filters-hl-sdl.log).
- Stock OpenFL over lime-flight Chromium matched 964/964. The 9.6 Chromium Graphics project matched 62/62 with eight internals cases excluded. See the [paired suite table](suite-paired.tsv).
