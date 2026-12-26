import { spawnSync } from 'node:child_process';
import { applyTypedCalls } from './flight-typed-calls.mjs';
import { copyFileSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { flightHxCommit, flightSourceCommit, nativeManifestPatches, nativeOverlayPatches } from './flight-pin.mjs';

const [flightPath, hashLinkPath, packagePath, ...options] = process.argv.slice(2);
// --release builds Flight's release profile (lime-flight's cached library); the default is the tuned dev profile the
// gates have used. A HashLink headers path of - builds no HashLink adapter.
const network = options.includes('--allow-network') ? '--allow-network' : undefined;
const cargoProfile = options.includes('--release') ? 'release' : 'dev';
if (!flightPath || !hashLinkPath || !packagePath || options.some(option => !['--allow-network', '--release'].includes(option))) {
  throw new Error('Usage: node lime/tools/flight/build-flight-desktop.mjs <Flight-hx checkout> <HashLink headers|-> <output directory> [--allow-network] [--release]');
}

const flight = path.resolve(flightPath);
const headers = hashLinkPath === '-' ? null : path.resolve(hashLinkPath);
const output = path.resolve(packagePath);
// lime-flight's root (lime/): the overlays and patches are relative to it
const root = path.resolve(import.meta.dirname, '../..');
// OPENFL_FLIGHT_STAGE3D_STOCK=1 adds Flight's GLSL-to-WGSL translation for the dev Stage3D lane (openfl_flight_stage3d_wgpu_stock).
const stockStage3D = process.env.OPENFL_FLIGHT_STAGE3D_STOCK === '1';
const overlays = ['compression', 'desktop-audio', 'desktop-audio-samples', 'desktop-bitmap', 'desktop-dialog', 'desktop-display', 'desktop-filters', 'desktop-input', 'desktop-gamepad', 'desktop-graphics', 'desktop-keyboard', 'desktop-scene', 'desktop-shape-rasterizer', 'desktop-stage3d-wgpu', 'desktop-text', 'desktop-text-canvas', 'desktop-tiles', 'desktop-video', 'desktop-wgpu-display', 'desktop-wgpu-filter', 'desktop-window',
].map(directory => ({
  directory: path.resolve(import.meta.dirname, '../../native/flight', directory),
  name: `openfl_${directory.replaceAll('-', '_')}`,
  hasBindings: !['desktop-shape-rasterizer', 'desktop-wgpu-display', 'desktop-wgpu-filter'].includes(directory),
}));
const nativeBindings = overlays.filter(overlay => overlay.hasBindings);
const temporary = mkdtempSync(path.join(os.tmpdir(), 'openfl-flight-desktop-'));
// Cargo reads .cargo/config.toml from parent directories, so the dev profile tuning reaches the
// checkout below without patching Flight's Cargo.toml.
mkdirSync(path.join(temporary, '.cargo'));
copyFileSync(path.join(root, 'native/flight/cargo-dev-profile.toml'), path.join(temporary, '.cargo/config.toml'));

try {
  const checkout = path.join(temporary, 'flight-hx');
  run('git', ['clone', '--quiet', '--shared', flight, checkout]);
  run('git', ['checkout', '--quiet', '--detach', flightHxCommit], checkout);
  symlinkSync(path.join(flight, 'node_modules'), path.join(checkout, 'node_modules'), 'junction');
  const originalProducer = path.join(flight, '.dependencies/flight');
  if (existsSync(originalProducer)) {
    mkdirSync(path.join(checkout, '.dependencies'));
    symlinkSync(originalProducer, path.join(checkout, '.dependencies/flight'), 'junction');
  }

  const profilePath = path.join(checkout, 'tools/native/host-profile.mjs');
  const profile = readFileSync(profilePath, 'utf8');
  // Stage3D translates authored GLSL and loads naga IR modules, so flight-ffi's wgpu dependency
  // needs its glsl and naga-ir features. Cargo enables them from the command line.
  const extraFeatures = "'host-text', 'host-winit'";
  const extraDefines = "'FLIGHT_HOST_TEXT', 'FLIGHT_HOST_WINIT'";
  if (!profile.includes(extraFeatures) || !profile.includes(extraDefines))
    throw new Error('The pinned Flight-hx desktop host profile changed');
  // Flight's Winit host links the canvas host (84b628fed), so the header has its section too.
  const canvasDefines = "'FLIGHT_HOST_AUDIO_CODECS', 'FLIGHT_HOST_IMAGE_CODECS'";
  if (!profile.includes("'FLIGHT_HOST_CANVAS'") && !profile.includes(canvasDefines))
    throw new Error('The pinned Flight-hx desktop host profile changed');
  writeFileSync(profilePath, profile
    .replace(canvasDefines, "'FLIGHT_HOST_AUDIO_CODECS', 'FLIGHT_HOST_CANVAS', 'FLIGHT_HOST_IMAGE_CODECS'")
    .replace(extraFeatures, "'host-shell', 'host-text', 'host-video-gl', 'host-video-wgpu', 'host-winit', 'wgpu/glsl', 'wgpu/naga-ir'"
      + (stockStage3D ? ", 'glsl-to-wgsl'" : ''))
    .replace(extraDefines, "'FLIGHT_HOST_SHELL', 'FLIGHT_HOST_TEXT', 'FLIGHT_HOST_VIDEO_GL', 'FLIGHT_HOST_VIDEO_WGPU', 'FLIGHT_HOST_WINIT'"));

  const patchName = 'patches/flight/openfl-desktop.patch';
  const library = 'crates/flight-ffi/src/lib.rs';
  const patch = [
    `diff --git a/${library} b/${library}`, `--- a/${library}`, `+++ b/${library}`,
    `@@ -47,1 +47,${1 + overlays.length * 3} @@`, ' include!(concat!(env!("OUT_DIR"), "/ffi_generated.rs"));',
  ];
  const bridgeFiles = [];
  for (const {directory, name} of overlays) {
    patch.push('+', '+#[cfg(all(feature = "host-sdl", feature = "host-winit"))]', `+mod ${name};`);
    const bridge = `crates/flight-ffi/src/${name}.rs`;
    const source = readFileSync(path.join(directory, `${name}.rs`), 'utf8').trimEnd().split('\n');
    bridgeFiles.push(`diff --git a/${bridge} b/${bridge}`, 'new file mode 100644', '--- /dev/null', `+++ b/${bridge}`,
      `@@ -0,0 +1,${source.length} @@`, ...source.map(line => '+' + line));
  }
  const patches = nativeOverlayPatches.map(filename => readFileSync(path.join(root, filename), 'utf8').replace(/\r?\n$/, ''));
  writeFileSync(path.join(checkout, patchName), [...patch, ...bridgeFiles, ...patches, ''].join('\n'));
  const manifestPath = path.join(checkout, 'patches/flight/manifest.json');
  const manifest = JSON.parse(readFileSync(manifestPath, 'utf8'));
  if (manifest.sourceCommit !== flightSourceCommit) throw new Error('Flight native patch base does not match the OpenFL source pin');
  for (const [source, destination] of nativeManifestPatches) {
    copyFileSync(path.join(root, source), path.join(checkout, destination));
    manifest.patches.push(destination);
  }
  manifest.patches.push(patchName);
  writeFileSync(manifestPath, JSON.stringify(manifest, null, 2));

  // Use Flight-hx's normal native build and HashLink linker. Add our small
  // adapter to the same library so Flight records the resulting binary hash.
  const names = nativeBindings.map(overlay => overlay.name);
  for (const {directory, name} of nativeBindings) {
    for (const file of [`${name}.h`, `${name}_hl.c`]) {
      copyFileSync(path.join(directory, file), path.join(checkout, 'patches/flight', file));
    }
  }
  const buildPath = path.join(checkout, 'tools/native/build.mjs');
  const builder = readFileSync(buildPath, 'utf8');
  const position = 'if (hlInclude) {\n  if (!existsSync(path.join(hlInclude,';
  if (!builder.includes(position)) throw new Error('The pinned Flight-hx HashLink build entry point changed');
  writeFileSync(buildPath, builder.replace(position, `const openflOverlays = ${JSON.stringify(names)};
for (const name of openflOverlays) {
  copyFileSync(path.join(root, 'patches/flight', name + '.h'), path.join(path.dirname(header), name + '.h'));
}
if (hlInclude) {
  const adapter = path.join(emitted, 'flight_hl.c');
  const overlays = openflOverlays.map(name => readFileSync(path.join(root, 'patches/flight', name + '_hl.c'), 'utf8'));
  writeFileSync(adapter, [readFileSync(adapter, 'utf8'), ...overlays].join('\\n'));
  if (!existsSync(path.join(hlInclude,`));

  const host = ['--host-profile', 'desktop'];
  const networkArgs = network ? [network] : [];
  const cargoEnvironment = { ...process.env, CARGO_INCREMENTAL: process.env.CARGO_INCREMENTAL ?? '0' };
  // Cargo runs in a temporary checkout and Flight strips staged Unix libraries.
  if (process.platform !== 'win32') cargoEnvironment.CARGO_PROFILE_DEV_DEBUG ??= '0';
  run(process.execPath, ['tools/externs/generate.mjs', ...host, ...networkArgs], checkout, cargoEnvironment);
  const hashLink = headers ? ['--hl-include', headers] : ['--without-hl'];
  run(process.execPath, ['tools/native/build.mjs', ...host, '--profile', cargoProfile, ...hashLink, ...networkArgs], checkout, cargoEnvironment);
  const archive = path.join(temporary, 'flight-desktop.zip');
  run(process.execPath, ['tools/package-haxelib.mjs', ...host, '--out', archive], checkout);
  // The staged archive is self-contained. Release the Cargo build tree first.
  rmSync(checkout, { recursive: true, force: true });
  mkdirSync(output, { recursive: true });
  run('unzip', ['-q', '-o', archive, '-d', output], temporary);
  for (const {directory, name} of nativeBindings) {
    copyFileSync(path.join(directory, `${name}.h`), path.join(output, 'native/include', `${name}.h`));
  }
  console.log(`Typed Flight calls: ${applyTypedCalls(output)} hxcpp facade functions`);
} finally {
  rmSync(temporary, { recursive: true, force: true });
}

function run(command, args, cwd, env = process.env) {
  const result = spawnSync(command, args, { cwd, env, stdio: 'inherit' });
  if (result.error) throw result.error;
  if (result.status !== 0) throw new Error(`${command} failed (${result.status ?? result.signal})`);
}
