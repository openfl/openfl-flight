// The Flight build this library targets. Apps are built against a Flight package of this version
// from flight-hx at this commit (its release tag), which pins Flight at flightSourceCommit.
export const flightPackageVersion = '0.8.0';
export const flightHxTag = '0.8.0';
export const flightHxCommit = 'daaf753ce3ebc3d4fc1479a1c38f569984611f34';
export const flightHxRepository = 'https://github.com/flighthq/flight-hx';
// flight-producer.mjs bindingsHash of flight-hx at flightHxCommit, which the flight 0.8.0 haxelib on lib.haxe.org
// holds byte for byte: its lib/ and generated/externs.
export const flightBindingsHash = 'd5145056f71aa1a8f3530fefa33052cb9c7dc4af837805b1b4ca79b08ae99ee7';
export const flightSourceCommit = '5b2a561c5ce5b31dd3b176a5ab6b5e246d9cf603';
// [Flight source file(s), patch path relative to lime/] applied when bundling Flight's ESM sources.
export const webSourcePatches = [
  [['packages/render-gl/src/glTextureUpload.ts'], 'native/flight/gl-data-upload/unpack-premultiply-reset.patch'],
  // Shared with the desktop build (nativeOverlayPatches): the TypeScript packages and their Rust ports
  [[
    'crates/flight-scene2d-gl/src/gl_rich_text.rs',
    'crates/flight-scene2d-gl/src/gl_text_label.rs',
    'crates/flight-scene2d-wgpu/src/wgpu_rich_text.rs',
    'crates/flight-scene2d-wgpu/src/wgpu_text_label.rs',
    'crates/flight-text/src/lib.rs',
    'crates/flight-text/src/rich_text.rs',
    'crates/flight-text/src/text_label.rs',
    'crates/flight-text/src/types.rs',
    'crates/flight-textlayout/src/sugar_tests.rs',
    'crates/flight-textlayout/src/text_layout.rs',
    'crates/flight-textlayout/src/types.rs',
    'crates/flight-textlayout/tests/common.rs',
    'crates/flight-textlayout/tests/text_layout_test.rs',
    'packages/scene2d-canvas/src/canvasRichText.ts',
    'packages/scene2d-canvas/src/canvasTextLabel.ts',
    'packages/scene2d-dom/src/domRichText.ts',
    'packages/scene2d-dom/src/domTextLabel.ts',
    'packages/scene2d-gl/src/glRichText.ts',
    'packages/scene2d-gl/src/glTextLabel.ts',
    'packages/scene2d-wgpu/src/wgpuRichText.ts',
    'packages/scene2d-wgpu/src/wgpuTextLabel.ts',
    'packages/text/src/richText.ts',
    'packages/text/src/textLabel.ts',
    'packages/text/src/types.ts',
    'packages/textlayout/src/textLayout.test.ts',
    'packages/textlayout/src/textLayout.ts',
    'packages/textlayout/src/types.ts',  ], 'native/flight/text-alignment/alignment-pixel-snap.patch'],
  // Applied after alignment-pixel-snap.patch: align a line in the width left of its right margin
  [[
    'crates/flight-textlayout/src/text_layout.rs',
    'crates/flight-textlayout/tests/text_layout_test.rs',
    'packages/textlayout/src/textLayout.test.ts',
    'packages/textlayout/src/textLayout.ts',
  ], 'native/flight/text-alignment/alignment-right-margin.patch'],
];
// Flight patches the desktop build applies, relative to lime/: [patch, path in Flight-hx's patch manifest], then the
// patches appended to the generated overlay patch.
export const nativeManifestPatches = [
  ['native/flight/desktop-text-canvas/flight-canvas.patch', 'patches/flight/openfl-desktop-text-canvas.patch'],
];
export const nativeOverlayPatches = [
  'native/flight/desktop-window/sdl-gl-context-sharing.patch',
  'native/flight/text-alignment/alignment-pixel-snap.patch',
  'native/flight/text-alignment/alignment-right-margin.patch',
];
