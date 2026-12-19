# Lime 8.4 HashLink baseline before b18

The tested base was `18cbc0c9`. The run selected each of the 188 registered Lime 8.4.0-rc.1 classes in a separate generated project, built it through lime-flight with `haxelib run lime build linux -hl -release -Dtravis`, and ran the staged HashLink bytecode under Xvfb. It used the pinned Flight desktop SDK and the cached native-library setup from the prior Lime proof. The Lime harness applied its normal public-network case exclusions. No CFFI override was supplied.

| Metric | Count |
| --- | ---: |
| Classes attempted | 188 |
| Classes compiled | 145 |
| Class build failures | 43 |
| Classes that printed “No tests executed” | 91 |
| Classes that executed tests | 54 |
| Tests executed | 990 |
| Tests passed | 949 |
| Tests failed | 41 |

All 145 compiled classes emitted their completion marker. No command timed out. The [class table](classes.tsv) records build and run status, counts, and the exact empty-report flag. Tests executed counts passed plus failed test methods. utest's synthetic empty-run failure is represented by its own flag and run exit.

Every registered class is included. The source-guard column marks any class file with a conditional that references `lime_cffi`, including partially guarded classes. There are 125 such files, of which 79 built and printed “No tests executed.” That column records source syntax and leaves the reason for each empty report open. Per-class logs and structured case results are under `classes/`.

The workspace had 29 GB free before the sweep. Each temporary class build was removed after its logs and structured results were recorded.
