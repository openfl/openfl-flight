# Quimby cache cleanup

The verification scratch tree under `repo/build-cache` occupied 69.514 GiB across 35 top-level directories. The [full inventory](top-level-before.tsv) gives the allocated size of each directory before cleanup. The largest entries were proof-6b9d6892 (6.943 GiB), proof-aebd1004 (6.004 GiB), proof-23272dff (5.858 GiB), proof-29972c0c (4.869 GiB), and proof-b24d3b0a (4.793 GiB).

I preserved 32,728 scratch evidence files under the agent-root `evidence/legacy-build-cache`, verified the latest gate and browser records were present there, and left the committed evidence in `repo/evidence`. I moved the offline Cargo registry to the agent-root `build-cache/cargo-home` and removed the retired scratch tree with `agent.sh cache clear`. I verified that `repo/build-cache` is absent and only the main Git worktree remains.

After cleanup, the agent-root cache measured 544 MiB, the preserved scratch evidence measured 441 MiB, and committed evidence measured about 320 MiB. Together they occupied about 1.27 GiB. The shared host filesystem showed 154 GiB available at the final check.

Future verification should source the agent-local `cache-env.sh` after the project toolchain environment. It points Cargo targets, hxcpp, native toolkit files, npm, temporary files, and the single gate output at the agent-root `build-cache`. It limits hxcpp to one compiler thread. Run hxcpp builds one at a time, preserve gate results in evidence, then clear the named `gate-output` before starting another gate.
