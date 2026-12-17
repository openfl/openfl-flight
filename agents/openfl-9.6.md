# OpenFL 9.6 compatibility plan

Track OpenFL `9.6.0-dev` at `ca023f9ed94f6d69f93ebb4fb5d18502e255b554`
with stock Lime `8.4.0-rc.1`. The OpenFL archive still declares `9.5.2` in
`haxelib.json`. The archive hash and source digest identify the development
tree. The [9.5.2 API](../test/fixtures/openfl-9.5.2-public-api.json) and its
behavior fixtures remain the release gate. The 9.6 snapshot is a separate
Haxe declaration inventory for JavaScript, HashLink, hxcpp, Flash, AIR,
mobile and eval. [Source pins](../test/harness/vendored-sources.json)

```sh
node scripts/check-public-api.mjs --openfl-96-reference \
  "$OPENFL_96_SOURCE" build/openfl-96-api-reference.log --write-snapshot
```

## XML and E4X

Start with `openfl.xml.XMLNodeType`, `XMLNode` and `XMLDocument`. Preserve
node identity and parent/sibling links through detach, append, insertion,
clone and parse. Match the native XML document checks for text, elements,
attributes, namespace lookup, escaping and serialization. Keep `haxe.Xml`
as an implementation detail where it can preserve the required node model.

Port the pinned `XML` and `XMLList` Haxe abstracts with the five internal
E4X modules. Reuse the existing `openfl.utils.Namespace` and `QName` types.
Verify namespace and wildcard lookup, empty results, descendant and
attribute selection, live list deletion, mutation through lists, equality,
settings, comments, processing instructions and serialization. Run the
unchanged `tests/xml` project against the paired 9.6 stock runs on native
and Chromium. [Pinned XML source](https://github.com/openfl/openfl/tree/ca023f9ed94f6d69f93ebb4fb5d18502e255b554/src/openfl/xml)

Status: the package and its `Namespace`, `QName` and `Lib.delete` additions
are carried from the pin. The unchanged `tests/xml` project passes all 216
stock cases on Flight HashLink and hxcpp (SDL and Winit) and Chromium. The
9.5.2 API check accepts declarations absent from 9.5.2 only when they match
this pin's snapshot. [Carried XML record](flight-gaps.md#carried-openfl-96-xml-and-e4x)

Use the existing Royale E4X emitter and `XMLJS.swc` work to check AS3
syntax, type identity, and `for each` over XML and XMLList. Exercise the
published module and SWC paths before mapping the Flash names to one
runtime representation. [Royale mapping](starling-royale-mapping.md#xml)
· [Royale iteration patch](../scripts/npm/royale/e4x-iteration.patch)

## Soft keyboard, security and vertical sync

- Port `SoftKeyboardEvent` and `SoftKeyboardTrigger` with their constructors,
  cloning, `toString`, compatible string constants and dispatch payloads.
  Check AIR activation and cancelation, then map requests and focus changes
  through the existing host input layer. Record Flash-referenced differences
  in `flight-gaps.md`. The pinned development source has two event type
  mismatches and one misspelling. [OpenFL proposal](openfl-upstream.md#soft-keyboard-event-types-and-deactivation-name)
- Port `SecurityPanel` and its relation to `Security.showSettings` using the
  documented Flash panel names. Exercise the conversion and selected panel
  before connecting it to supported platform settings. [Pinned SecurityPanel](https://github.com/openfl/openfl/blob/ca023f9ed94f6d69f93ebb4fb5d18502e255b554/src/openfl/system/SecurityPanel.hx)
- Port `VsyncStateChangeAvailabilityEvent` and `Stage.vsyncEnabled` with the
  shared host owner. Stock 9.6 declares the AIR event and leaves runtime
  signaling to the platform. Confirm which SDL and Winit surfaces can change
  presentation mode and when their capability changes before dispatching the
  event. Verify its constructor, clone, event string and availability field
  separately from host switching. [Pinned Vsync event](https://github.com/openfl/openfl/blob/ca023f9ed94f6d69f93ebb4fb5d18502e255b554/src/openfl/events/VsyncStateChangeAvailabilityEvent.hx)

## Acceptance

Use the [unmodified upstream suites](../test/harness/openfl-suite/README.md)
for each edition. Compare only stock-passing case identities on the paired
runtime. Report target-only and skipped cases alongside those totals. Keep
first attempts and retries visible in [remaining work](remaining-work.md).
Capture explicit Flash exceptions with references in
[Flight gaps](flight-gaps.md) and record changes proposed to OpenFL in
[upstream notes](openfl-upstream.md).
