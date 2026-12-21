# Flight re-pin verification for 55de74cd

The candidate was reconstructed from Review's parcel on its declared seed. Flight develop 524eb196 and Flight-hx dfbafe0a were fetched by exact commit. Both Git tree IDs and the SHA-256 values of the unprefixed `git archive --format=tar.gz` archives match the candidate manifest. The initial GitHub codeload archives used prefixed paths and different hashes. The verified archive layout was used for the pin check. See the [source provenance](source-pins.txt).

The offline Linux64 desktop SDK rebuild with `OPENFL_FLIGHT_STAGE3D_STOCK=1` exited 0. See the [build log](logs/sdk-build.log), [SDK manifest](sdk-Linux64.json), and [binary hashes](sdk-sha256.txt).

## Full gate and packaging suites

All 228 commands passed. The wrapper exited 0. Step 165 passed on its first execution, with both the HashLink clipboard adapter and peer reporting success. The gate retained the first 82 recorded successful commands and resumed at step 83 with four hxcpp compiler workers inside one build at a time. The source, command order, and shared cache remained the same.

All six URLLoader wire steps passed. The npm build, public API comparison, smoke tests, SWC build and Royale checks passed. All 22 AS3 acceptance cases passed. See the [per-command results](gate-steps.tsv), [clipboard log](gate-steps/165-L212.log), and [AS3 acceptance log](gate-steps/228-L280.log).

## Lime 8.4 regression selector

Both runtimes reported all 227 methods with the exact 23-class selector in the checked-in README. Each reported 216 passes, two failures, and nine environmental skips. The two failing methods were OpenGL software fallback and window stacking. Stacking contributed two assertion failures. All four compositor methods emitted the missing-xprop skip trace, including the transparent-window case Builder observed failing. HashLink had 571/574 passing assertions and hxcpp had 572/575. See the [method results](lime-methods.tsv) and [raw assertion totals](lime-summary.tsv).
