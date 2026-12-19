# Verification of suite runner fix d07e13ce

The reconstructed tree changed only the OpenFL suite runner outside the evidence directory, so both editions reused the exact npm package built for `bd739583`. The full ESM catalogs were paired with the `bd739583` runs across 32 projects on 9.5.2 and 34 on 9.6.

- `BitmapDataTest.test_new_` moved from skip to pass in both editions. BitmapData improved from 55/56 to 56/56, with its one expected Lime-image divergence and two not-applicable cases unchanged.
- These were the only raw case-status changes across both editions. Builds and project run dispositions matched the baseline. Overall paired results improved from 817/821 to 818/821 on 9.5.2 and from 839/847 to 840/847 on 9.6. See [project comparisons](esm-paired.tsv) and [raw case changes](esm-case-delta.tsv).
- Every project covered by a method-removal entry was staged through both runner versions. The staging diff shows metadata cleanup in BitmapData, filters and Stage3D. The filters and Stage3D metadata was conditional on Flash and produced no npm ESM case-status changes. See [staging diff](restage.log).
