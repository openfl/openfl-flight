# Pinned C++ comparison triage — 2026-11-16

Flight **d08b491294ac3717e908db471686c5155999aefb (0.4.0)**,
Haxe 4.3.7, hxcpp 4.3.2, Linux x86_64. This is the legacy pin, not the
separate Flight 0.6.0 native migration gate.

## Complete run and scope

With `HXCPP_CHECK_POINTER` and `HXCPP_STACK_TRACE`, the full C++ harness builds,
starts, and completes **all 102 scenarios without a process abort**. The first
complete run was **83 pass / 19 fail**. Reconciliation then preserved builder2's
independently reviewed Dictionary entry alongside builder's fourteen approved
entries. A fresh build/run of that combined tree is **84 pass / 18 fail**
(runtime exit 1). The same combined tree passes **102/102 on interp**.
The combined-tree full run tested code revision `0efe150`; later report/probe-only
commits do not change the full harness. No fixtures were recaptured or edited.

The policy now has fifteen exact scenario/path entries. The additional
Dictionary entry was approved separately by review (`review-33f681b1`) and
landed through builder2; it was not inferred from this failure list. None of
the twelve new default candidates below has been added to the policy.

The comparator reports the first mismatch per failed scenario. These counts
do not mean that each failed scenario contains only one differing path.

## Classification of all eighteen remaining failures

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

This report does not change that scenario, add a true/false equivalence, or add a
URLVariables guard. The earlier authorized DisplayAdvancedScenario typed Error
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
and do not establish full legacy-pin HL parity. With fifteen entries, there are
131 policy checks per target (interp equivalence disabled; C++/HL enabled).

When enabling stack traces over an older native build, run the generated
project's clean target first, as documented in the harness README. An initial
incremental attempt linked stale Debug.o and failed; the successful complete
run followed `haxelib run hxcpp Build.xml clean` in `build/test/harness-cpp` and
a clean native rebuild. No hxcpp or Flight dependency was patched.

Local full-run logs: `/tmp/builder-pointer-clean-cpp-{build,run}.log` (83/19),
`/tmp/builder-post-rebase-cpp-{build,run}.log` (84/18),
`/tmp/builder-post-rebase-interp.log` (102/102). The full C++ run remains a failing
compatibility gate. Existing null-filter, null-timeline, and null-dispatch guards
are retained; pointer checks allow the other scenarios to complete without
additional site-specific guards.
