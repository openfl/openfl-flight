// The Flight pin lives with the app build tooling in host/; development patch lists live here.
export { flightPackageVersion, flightHxCommit, flightSourceCommit, webSourcePatches } from '../host/scripts/flight-pin.mjs';

export const nativeManifestPatches = [
  ['native/desktop-text-canvas/flight-canvas.patch', 'patches/flight/openfl-desktop-text-canvas.patch'],
];

export const nativeOverlayPatches = [
  'native/desktop-window/winit-x11-notices.patch',
  'native/desktop-window/sdl-background-watch.patch',
  'native/desktop-gamepad/sdl-gamepad-vanished.patch',
  'native/desktop-window/sdl-transparent-window.patch',
  'native/desktop-window/sdl-drop-events.patch',
  // Locks sdl3-src to the patched copy below, which the desktop build gives Cargo through [patch.crates-io].
  'native/desktop-window/sdl3-src-lock.patch',
];

// crates.io sources the desktop build patches. Each is unpacked from Cargo's download cache (or fetched with
// --allow-network), checked against the checksum Flight's Cargo.lock pins, and patched.
export const nativeCratePatches = [
  {
    name: 'sdl3-src',
    version: '3.4.22',
    checksum: '2cbd7913d7516da9b6b06701ef3b0b6f0aaba998d3ab8845c87cddd649ba30bd',
    patch: 'native/desktop-window/sdl3-src-wm-name.patch',
  },
];
