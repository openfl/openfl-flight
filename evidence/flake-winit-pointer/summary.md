# Winit HashLink pointer gate repeat on cc67730f

| Condition | Runs | Failures |
| --- | ---: | ---: |
| Baseline | 20 | 0 |
| Four concurrent CPU workers | 10 | 0 |

All 30 runs exited 0 and reported the Winit pointer PASS marker. No failure messages were observed.

The app was built once from the replayed cc67730f parcel tree. The replay and the delivered aggregate diff produced identical trees. The native build inputs matched the verified 86ea39d1 SDK, which was reused. Each trial used the gate's Xvfb invocation and Winit environment. Four `yes` workers wrote to `/dev/null` throughout the loaded series.

The [run table](results.tsv) names the exit code and last-30-lines log for every run. See the [tested tree](tested-tree.txt) and [build log](build.log).
