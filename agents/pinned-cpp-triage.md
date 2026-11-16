# Pinned C++ comparison triage — 2026-11-16

Flight **d08b491294ac3717e908db471686c5155999aefb (0.4.0)**,
Haxe 4.3.7, hxcpp 4.3.2, Linux x86_64. This is the legacy pin, not the
separate Flight 0.6.0 native migration gate.

## Reviewed follow-up: 97 pass / 5 known reference-target failures

Integration independently repeated a clean checked-pointer full build/run and
confirmed 97/5, all 102 completed, exit 1, no abort, with the same five scenario
names. See the current matrix and its independent full C++ checkpoint.

Review decisions `review-391f3627` and `review-5b443b77` are implemented. The
normal checked-pointer C++ harness builds and completes **102 scenarios: 97 pass,
5 fail, no abort**, runtime exit 1. Full interp remains **102/102 pass**. The
policy now has **45 approved exact paths**; all **371 checks** pass separately
on interp (disabled), C++, and HL 1.14 (enabled). This is still a failing full
C++ compatibility gate; known differences remain visible as failures.

The twelve initially approved paths exposed further mismatches previously hidden
by the first-mismatch comparator. A diagnostic using Haxe JsonAssert recursively
collected all leaves, and review approved eighteen additional exact null/default
paths. The policy retains only Bool/Int/Float; UInt and ObjectEncoding are named
as Int-backed abstracts in their entries. No derived Boolean is normalized.

This batch also corrects URLVariables.decode(null) after existing fields are
cleared, uses Array<File> from creation in the FileListEvent observation, checks
missing-path existence in the headless filesystem host, and checks bitmap result
types in the noise/Perlin observations. Public signatures/default initializers
and all fixture bytes are unchanged. BitmapData adapter source is unchanged.

### The complete remaining difference set

An exhaustive JsonAssert diagnostic found **six differing leaves in five
scenarios**, matching the normal harness's five failed scenarios:

| Scenario / exact path under `fixture` | Captured → C++ | Known reference-target difference |
| --- | --- | --- |
| `events/event-basics` / `preventDefault.nonCancelableStaysFalse` | false → true | Scenario evaluates `nonCancelableAfter == false`. Interp's [unset Bool](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/events/Event.hx#L755-L776) is null; C++ returns false through [isDefaultPrevented](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/events/Event.hx#L859-L861). This derived Boolean is outside null/default equivalence. |
| `net/datagram-socket` / root shape | two fields → six fields | Interp fixture records a construction String; C++ supports native UDP. [Reference constructor](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/net/DatagramSocket.hx#L109-L116) and adapter both instantiate UdpSocket. |
| `system/capabilities` / `system.totalMemoryNumberIsFloat` | false → true | [Reference getter](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/system/System.hx#L277-L302) returns totalMemory Int zero on interp and Float GC.memInfo64 on C++; the scenario tests Type.typeof. |
| `ui/keyboard` / `locks.capsLockIsBool`, `locks.numLockIsBool` | false → true (both) | Type.typeof observes interp null versus native Bool for [the two uninitialized fields](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/ui/Keyboard.hx#L548-L554). |
| `utils/byte-array` / `zeroMemory.allZero` | false → true | [Reference resize](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/utils/ByteArray.hx#L1804-L1822) zeroes native storage, while [eval's incomplete __setData branch](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/utils/ByteArray.hx#L1830-L1842) retains the interp limitation. |

Review explicitly classified the four derived Boolean leaves alongside UDP and
ByteArray as known reference-target differences. They have no comparison override,
fixture edit, scenario correction, or adapter change in this batch.

### File and bitmap reductions

**File:** cpp stat for a missing path produces a zero/epoch structure rather than
throwing. The previous adapter host wrapped it as real Flight metadata, producing
Date(0). Checking existence before stat fixes both cached dates. The reduced
[File probe](../test/harness/probes/PinnedFileStatProbe.hx) passes on interp and
C++: missing stat is null; a cached File retains null dates after an external
write; a fresh File receives real timestamps and size. The same unchecked pattern
exists in pinned Flight's Lime host. The [filed host gap](flight-gaps.md#2026-11-16-missing-path-stat-returns-fabricated-epoch-metadata)
qualifies source proof versus runtime proof and records that 0.6.0 has no
FileSystem/FileStat binding to test; it does not claim a 0.6 fix.

**Bitmap noise:** the two seeds differ in all 32 pixels and 64 stored/straight
RGBA bytes. Creating the second bitmap leaves the first unchanged. Direct Flight
comparison returns a difference bitmap, and the adapter returns BitmapData as
specified. The scenario's `Dynamic != Int` check coerced that object to numeric
zero on hxcpp 4.3.2. This is **class (d), a harness bug**, not a Flight or adapter
pixel defect. The corrected noise/Perlin checks require BitmapData for a difference
and actual Int zero for equality. The [bitmap probe](../test/harness/probes/PinnedBitmapNoiseProbe.hx)
and dependency-free [coercion probe](../test/harness/probes/PinnedCppSemantics.hx)
pass on both targets. Casting the zero literal to Dynamic is optimized into the
same mixed comparison; explicit result-type checks avoid that coercion.

An early diagnostic local also inferred Int from a subsequent numeric comparison;
explicitly declaring its result Dynamic revealed the correct BitmapData class.
Final conclusions use typed observations and direct buffers. A JSON serialization
artifact involving a surrogate-pair string was discarded: Haxe JsonAssert and
the normal harness both pass text/surface. No text defect is claimed.

Full run: code revision `5ff2c4a` (report-only commits follow), logs
`/tmp/builder-complete-batch-cpp-{build,run}.log` and
`/tmp/builder-complete-batch-interp.log`. The exhaustive native diagnostic and
both committed probe bodies ran together in
`/tmp/builder-defect-probe/cpp-final.log`; the probe files were copied unchanged
into that runner's classpath. The auditor note in flight-stack.md records both
shared capture/compare corrections. No fixtures were recaptured.

## Initial complete-run checkpoint (historical)

With `HXCPP_CHECK_POINTER` and `HXCPP_STACK_TRACE`, the full C++ harness builds,
starts, and completes **all 102 scenarios without a process abort**. The first
complete run was **83 pass / 19 fail**. Reconciliation then preserved builder2's
independently reviewed Dictionary entry alongside builder's fourteen approved
entries. A fresh build/run of that combined tree was **84 pass / 18 fail**
(runtime exit 1). The same combined tree passed **102/102 on interp**.
The combined-tree full run tested code revision `0efe150`; later report/probe-only
commits do not change the full harness. No fixtures were recaptured or edited.

At this checkpoint the policy had fifteen exact scenario/path entries. The additional
Dictionary entry was approved separately by review (`review-33f681b1`) and
landed through builder2; it was not inferred from this failure list. The twelve
default candidates below were not yet approved at that checkpoint; subsequent
approvals and the current result are recorded above.

The comparator reports the first mismatch per failed scenario. These counts
do not mean that each failed scenario contains only one differing path.

## Initial classification of eighteen failures

Categories follow review's requested breakdown:

- **(a)** Source-qualified static-default candidate; further approval required.
- **(b)** Null-argument behavior differs even with checked pointers enabled.
- **(c)** Observable non-default behavior difference. A reference-target
  difference is distinguished from an established adapter defect below.
- **(d)** Harness assumption about native values. The remaining case is array
  typing/identity, rather than another `Reflect.hasField` error.

| Category | Scenario / exact path (under `fixture`) | Captured → C++ | Source and assessment |
| --- | --- | --- | --- |
| a | `events/event-basics` / `preventDefault.nonCancelableAfter` | null → false | [`Event.__preventDefault:Bool`, constructor](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/events/Event.hx#L755-L776), returned by [`isDefaultPrevented():Bool`](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/events/Event.hx#L859-L861); noncancelable preventDefault leaves the field unset. |
| a | `events/construction` / `preventDefault.notCancelable.afterPrevent` | null → false | Same [uninitialized Event field](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/events/Event.hx#L755-L776) and [Bool return](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/events/Event.hx#L859-L861), distinct exact scenario/path. |
| d | `events/public-surface` / `constructors.ownership.fileListRetained` | true → false | Scenario casts `Array<Dynamic>` to `Array<File>`. Both [reference](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/events/FileListEvent.hx#L40-L51) and adapter constructors directly retain the typed argument. Native conversion changes its identity; a correctly typed array is retained. Reduced proof below. |
| a | `security/certificate-status` / `certificateDefaults.version` | null → 0 | [`version:UInt`](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/security/X509Certificate.hx#L103), [empty constructor](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/security/X509Certificate.hx#L25). UInt is an Int-backed abstract; review must approve eligibility and the exact entry. |
| a | `net/url-stream` / `defaults.objectEncoding` | null → 0 | Uninitialized [`objectEncoding:ObjectEncoding`](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/net/URLStream.hx#L105), [constructor](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/net/URLStream.hx#L125-L131); [`ObjectEncoding(Int)`](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/net/ObjectEncoding.hx#L45). |
| b | `net/url-types` / `variables.nullDecode.errorClass` | String → null | [URLVariables.decode](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/net/URLVariables.hx#L52-L61) first clears fields, then calls null String.split. C++ returns `[""]` without throwing, including with pointer checks. Any future explicit guard must preserve clearing-before-error order. |
| c | `filesystem/file` / `source.creationDateIsNull` | true → false | [Reference metadata population](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/filesystem/File.hx#L2095-L2117) caches dates; [getter](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/filesystem/File.hx#L2150-L2158) refreshes only when dirty. Adapter uses Flight stat and Date.fromTime. Native stat/cache behavior needs reduction; this derived Bool is not an eligible null/default equivalence. **Unresolved adapter candidate.** |
| a | `net/file-reference` / `initial.size` | null → 0 | Uninitialized [`size:Float`](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/net/FileReference.hx#L440), [getter returns that field](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/net/FileReference.hx#L1607-L1610). |
| a | `net/socket-basics` / `defaults.objectEncoding` | null → 0 | Uninitialized [`objectEncoding:ObjectEncoding`](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/net/Socket.hx#L184), [constructor](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/net/Socket.hx#L291-L304); [`ObjectEncoding(Int)`](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/net/ObjectEncoding.hx#L45). |
| c | `net/datagram-socket` / root object shape | only `constructionError,isSupported` → six fields | Interp fixture stops at a String construction error; native construction and loopback bind succeed. Both [reference](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/net/DatagramSocket.hx#L109-L116) and adapter instantiate the native UdpSocket. **Target capability difference, not a demonstrated adapter defect.** Disabling native UDP or normalizing object shapes would be unjustified. |
| a | `net/xml-socket` / `defaults.connected` | null → false | [`connected:Bool`](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/net/XMLSocket.hx#L97), [constructor without host does not assign it](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/net/XMLSocket.hx#L138-L150). |
| a | `net/surface` / `netStream.defaults.bufferTime` | null → 0 | Uninitialized [`bufferTime:Float`](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/net/NetStream.hx#L680), [constructor](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/net/NetStream.hx#L1188-L1201). |
| c | `display/bitmap-data` / `noise.seedChangesOutput` | true → false | Two noise seeds compare equal on C++; interp distinguishes them. Adapter noise is at `src/openfl/display/BitmapData.hx:921`, compare at line 396. A standalone check (`/tmp/builder-native-semantics/{interp,cpp}.log`) produces identical LCG sequences across targets and distinct sequences for the two seeds; this does not yet isolate pixel storage versus comparison. **Unresolved adapter/Flight candidate.** |
| a | `system/capabilities` / `security.exactSettings` | null → false | Uninitialized static [`Security.exactSettings:Bool`](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/system/Security.hx#L99). |
| a | `printing/print-job` / `defaults.pageHeight` | null → 0 | Uninitialized [`pageHeight:Int`](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/printing/PrintJob.hx#L96), [empty constructor](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/printing/PrintJob.hx#L180). |
| a | `ui/keyboard` / `locks.capsLock` | null → false | Uninitialized static [`capsLock:Bool`](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/ui/Keyboard.hx#L548). |
| a | `ui/game-input` / `device.enabledBefore` | null → false | Uninitialized [`GameInputDevice.enabled:Bool`](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/ui/GameInputDevice.hx#L26); [constructor assigns identity and controls, not enabled](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/ui/GameInputDevice.hx#L64-L84). |
| c | `utils/byte-array` / `zeroMemory.allZero` | false → true | Reference [resize allocates/zeroes bytes](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/utils/ByteArray.hx#L1804-L1822); [__setData has an explicit eval-only incomplete branch](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/utils/ByteArray.hx#L1830-L1842), versus replacing native backing bytes. **Reference-target divergence candidate, not evidence native zeroing is wrong.** Derived false→true is outside the approved null/default rule. |

Totals: **12 (a), 1 (b), 4 (c), 1 (d)**. The four (c) entries include two
unresolved adapter candidates and two target/reference differences; they are
not four certified adapter defects.

The nineteenth failure in the original run was `utils/dictionary` /
`fixture.basicUsage.getMissing`, null → 0. It is now **PASS** under the separately
approved exact entry. [Dictionary's V return](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/utils/Dictionary.hx#L79-L82)
unboxes a missing map value through `V = Int`.

## Harness and null-argument reductions

[`PinnedCppSemantics.hx`](../test/harness/probes/PinnedCppSemantics.hx) has no
OpenFL or Flight dependency. With the same compiler/runtime and pointer flags:

| Observation | Interp | C++ |
| --- | --- | --- |
| Cast Array<Dynamic> retained by an Array<Item> field | true | false |
| Correctly typed Array<Item> retained | true | true |
| Null String.split("&") | throws String | returns `[""]`, no exception |

Generated native FileListEvent code confirms the boundary: the scenario creates
a `cpp::VirtualArray`, passes it to a constructor accepting `Array<Dynamic>`,
then compares the original virtual-array pointer to the converted typed array.
The constructor itself assigns `this->files = files`.

At this initial checkpoint the scenario and URLVariables were unchanged. The
subsequent authorized corrections are recorded above; no true/false equivalence
was added. The earlier authorized DisplayAdvancedScenario typed Error
read and actual self-add capture observation remain in place. Other class
reflection uses are listed in [the auditor note](flight-stack.md#auditor-note-class-reflection-and-capture-provenance-2026-11-16).
No new reflection defect was needed to explain the remaining eighteen failures.

## Reproduction and verification

Run from the repository root with haxelib `flight` registered to the exact pin:

```sh
haxe test/harness/compare.hxml
HXCPP_COMPILE_THREADS=8 haxe test/harness/compare-cpp.hxml
./build/test/harness-cpp/Main
haxe test/harness/static-defaults-test.hxml --interp
HXCPP_COMPILE_THREADS=8 haxe test/harness/static-defaults-test.hxml -cpp build/test/static-defaults
./build/test/static-defaults/StaticDefaultsTest
haxe test/harness/static-defaults-test.hxml -hl /tmp/builder-policy-hl/policy.hl
/tmp/builder-policy-hl/hl /tmp/builder-policy-hl/policy.hl
haxe -cp test/harness/probes -main PinnedCppSemantics --interp
HXCPP_COMPILE_THREADS=8 haxe -cp test/harness/probes -main PinnedCppSemantics -D HXCPP_CHECK_POINTER -D HXCPP_STACK_TRACE -cpp build/test/pinned-cpp-semantics
./build/test/pinned-cpp-semantics/PinnedCppSemantics
```

The HL runner above is a local HL 1.14 runtime. Policy checks do not import Flight
and do not establish full legacy-pin HL parity. With the current forty-five entries, there are
371 policy checks per target (interp equivalence disabled; C++/HL enabled).

When enabling stack traces over an older native build, run the generated
project's clean target first, as documented in the harness README. An initial
incremental attempt linked stale Debug.o and failed; the successful complete
run followed `haxelib run hxcpp Build.xml clean` in `build/test/harness-cpp` and
a clean native rebuild. No hxcpp or Flight dependency was patched.

Local full-run logs: `/tmp/builder-pointer-clean-cpp-{build,run}.log` (83/19),
`/tmp/builder-post-rebase-cpp-{build,run}.log` (84/18),
`/tmp/builder-post-rebase-interp.log` (102/102). These historical counts were superseded by the 97/5 run above; full C++ remains a
failing compatibility gate. Existing null-filter, null-timeline, and null-dispatch guards
are retained; pointer checks allow the other scenarios to complete without
additional site-specific guards.
