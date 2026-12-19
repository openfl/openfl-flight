# Verification at 12803917

## Gate step 39

The failing check maps to PublicAlternateRenderEventWebSmoke, the first iteration of the gate loop at lines 52–55. Five sequential fresh builds all passed. All five checks timed out waiting for Public RenderEvent after about 30 seconds. Each check ran under the same Xvfb wrapper, and the npm verification began after the five replays. The failure reproduced 5/5 under these conditions. See the [run table](render-results.tsv) and individual logs.

## npm routes

The refreshed npm package built successfully. The full Royale alias probe passed over the rebuilt SWC. AS3 and Starling matched the previous 23/23 Flight and 17/23 reference results. Starling reached its main menu. No named AS3 outcome changed.

| ESM edition | c104a9d1 | 12803917 |
| --- | ---: | ---: |
| 9.5.2 | 895/897 | 895/897 |
| 9.6.0-dev | 919/926 | 921/924 |

The 9.5.2 named outcomes matched. On 9.6, `LoaderTest.test_contentHasItsLoaderInfoOffStage` and `DictionaryTest.testWeakKeysOfAnyType` moved from fail to pass. `ApplicationDomainTest.test_getDefinition` and `ApplicationDomainTest.test_hasDefinition` still report raw failures and are now recognized as expected divergences. These were the only changes by test name. See the [paired projects](esm-paired.tsv), [named deltas](esm-case-delta.tsv), and [AS3 comparison](as3-paired.tsv).
