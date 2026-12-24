// The Flight pin lives with the app build tooling in host/; development patch lists live here.
export { flightPackageVersion, flightHxCommit, flightSourceCommit, webSourcePatches } from '../host/scripts/flight-pin.mjs';

export const nativeManifestPatches = [
  ['native/desktop-text-canvas/flight-canvas.patch', 'patches/flight/openfl-desktop-text-canvas.patch'],
];

export const nativeOverlayPatches = [
  'native/desktop-window/sdl-drop-events.patch',
  'native/desktop-window/bindgen-generic-pointer.patch',
  'native/desktop-window/window-without-renderer.patch',
  'native/desktop-window/winit-event-wait.patch',
  'native/desktop-window/sdl-gl-context-sharing.patch',
];
