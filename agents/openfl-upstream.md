# OpenFL upstream proposals

## Soft keyboard event types and deactivation name

OpenFL `9.6.0-dev` at `ca023f9` declares `SOFT_KEYBOARD_ACTIVATING` and
`SOFT_KEYBOARD_DEACTIVATE` as `EventType<KeyboardEvent>`. Their documentation
describes `SoftKeyboardEvent` payloads, and `SOFT_KEYBOARD_ACTIVATE` already
uses that event class. The deactivation value is `softKeyboardDectivate`.

Proposed correction is to use `EventType<SoftKeyboardEvent>` for both
constants and spell the deactivation value `softKeyboardDeactivate`. Add
an assertion for the literal and compile a typed listener using each
constant to cover the payload contract.
[Pinned SoftKeyboardEvent source](https://github.com/openfl/openfl/blob/ca023f9ed94f6d69f93ebb4fb5d18502e255b554/src/openfl/events/SoftKeyboardEvent.hx)

## PerspectiveProjection uses a source-only constant in its tests

`PerspectiveProjectionTest.test_fieldOfView` and `test_focalLength` read
`PerspectiveProjection.TO_RADIAN` to calculate an expected value. The
published 9.5.2 npm Haxe declarations omit that field, so the entire `geom`
project fails to compile as a package consumer. Use `(Math.PI / 180.0)` in the
expected calculation. Keeping the same multiplication order preserves the
existing exact-value assertions. [9.5.2 PerspectiveProjection test](https://github.com/openfl/openfl/blob/b9df4e8d38be928135bb3273ea198b2572e76e5c/tests/geom/src/PerspectiveProjectionTest.hx)
