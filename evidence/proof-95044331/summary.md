# Native verification of review head 95044331

The desktop SDK used for the 74bfde23 run came from layout checkout `4ad98e0f`. Its build log ended on December 18, 2026 at 18:12:20 UTC. The cached checkout and the reviewed source differ in the Rust bitmap and filter overlays. The `native/` tree was identical at review heads 74bfde23 and 95044331. See the [SDK provenance](sdk-provenance.txt) and [cached artifact manifest](cached-sdk-Linux64.json).

I reconstructed 95044331 from Review's parcel in a detached worktree and ran `OPENFL_FLIGHT_STAGE3D_STOCK=1 node scripts/build-flight-desktop.mjs` with the pinned Flight-hx checkout, the same HashLink headers as the prior SDK, and a new output directory. The offline build exited 0. See the [build log](logs/rebuild.log) and [rebuilt artifact manifest](rebuilt-sdk-Linux64.json).

Future verification runs will record the SDK producer's `native/` tree and rebuild whenever it differs from the head under test.

## Focused gate results

All four builds and all six executions exited 0. Native bitmap operations passed on HashLink and C++ with the updated inner BevelFilter expectation. Public desktop stage passed on SDL and Winit under both runtimes, including the SDL filter-recipe checks that failed in the cached-SDK run. The packaged native library copies matched the rebuilt SDK hashes. See [command exit statuses](results.tsv) and the logs in this evidence directory.

The first probe launcher exited before running any checks because the mount namespace lacked permissions. The successful replay used `unshare -Ur -m bash probes.sh`. The replay covered the requested native sections of the gate.
