# Lime 8.4.0-rc.1 HashLink verification at 2a3c8200

The replay uses the 188 classes registered in the pinned Lime unit harness. Each class builds in a separate generated project through `haxelib run lime build linux -hl -release -Dtravis` and runs under Xvfb. The generated `TestMain` launcher supplies the HashLink `$_` value. The pre-b18 replay supplied that value directly. Both sweeps count unique test methods and record their build and run exits, completion markers, and empty reports. The harness's exclusions are applied in preparation.

The SDK was reused from `d754c732` after both `native/` and `host/native/` tree IDs matched and both SDK binaries matched their recorded hashes. See the [tested tree and SDK provenance](tested-tree.txt).

| Metric | Pre-b18 | Post-b18 full |
| --- | ---: | ---: |
| Classes attempted | 188 | 188 |
| Classes built and reporting completion | 145 | 114 |
| Class build failures | 43 | 74 |
| Classes reporting no tests executed | 91 | 51 |
| Classes executing at least one method | 54 | 63 |
| Classes with at least one passing method | 53 | 61 |
| Classes passing all executed methods with a clean exit | 40 | 42 |
| Test methods executed | 990 | 1,191 |
| Passed | 949 | 1,113 |
| Failed | 41 | 78 |
| Not applicable recorded | 0 | 3 |

No commands timed out. No class reported a setup failure. The sweep launcher exited 0 after collecting every class outcome.

- No previously unbuilt class gained a successful build. Thirty-one classes lost build coverage, including 25 that had reported no tests in the pre-b18 run.
- Fifteen classes newly executed at least one test method. Six classes lost execution coverage.
- Fourteen classes newly had at least one passing method. Six lost all passing methods. Twelve classes newly passed all executed methods with a clean exit, while ten lost that status.
- OpenGLTest built and completed with 24 passes, 12 failures, and three additional cases excluded by the not-applicable manifest. Its pre-b18 run had an empty report, and its focused d754c732 replay failed compilation.

The [class movement table](class-movement.tsv) names the classes in each transition. See the [post-b18 full column](../proof-lime84-precffi/classes.tsv), [current class results](classes.tsv), [first build diagnostics](build-failures.tsv), and [OpenGLTest outcomes](classes/graphics.OpenGLTest/outcome.json).
