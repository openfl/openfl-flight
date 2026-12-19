# Verification at 12803917

## Gate step 39

The failing check maps to PublicAlternateRenderEventWebSmoke, the first iteration of the gate loop at lines 52–55. Five sequential fresh builds all passed. All five checks timed out waiting for Public RenderEvent after about 30 seconds. Each check ran under the same Xvfb wrapper, and the npm verification began after the five replays. The failure reproduced 5/5 under these conditions. See the [run table](render-results.tsv) and individual logs.
