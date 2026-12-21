import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { appendFileSync, copyFileSync, existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, rmSync, symlinkSync, writeFileSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { flightHxCommit, flightSourceCommit, nativeCratePatches, nativeManifestPatches, nativeOverlayPatches } from './flight-source-patches.mjs';

const [flightPath, hashLinkPath, packagePath, network] = process.argv.slice(2);
if (!flightPath || !hashLinkPath || !packagePath || (network && network !== '--allow-network')) {
  throw new Error('Usage: node scripts/build-flight-desktop.mjs <Flight-hx checkout> <HashLink headers> <output directory> [--allow-network]');
}

const flight = path.resolve(flightPath);
const headers = path.resolve(hashLinkPath);
const output = path.resolve(packagePath);
const root = path.resolve(import.meta.dirname, '..');
// OPENFL_FLIGHT_STAGE3D_STOCK=1 adds Flight's GLSL-to-WGSL translation for the dev Stage3D lane (openfl_flight_stage3d_wgpu_stock).
const stockStage3D = process.env.OPENFL_FLIGHT_STAGE3D_STOCK === '1';
const overlays = ['compression', 'desktop-audio', 'desktop-audio-samples', 'desktop-bitmap', 'desktop-dialog', 'desktop-display', 'desktop-filters', 'desktop-input', 'desktop-gamepad', 'desktop-graphics', 'desktop-keyboard', 'desktop-scene', 'desktop-shape-rasterizer', 'desktop-stage3d-wgpu', 'desktop-text', 'desktop-text-canvas', 'desktop-tiles', 'desktop-video', 'desktop-wgpu-display', 'desktop-wgpu-filter', 'desktop-window',
].map(directory => ({
  directory: path.resolve(import.meta.dirname, '../native', directory),
  name: `openfl_${directory.replaceAll('-', '_')}`,
  hasBindings: !['desktop-shape-rasterizer', 'desktop-wgpu-display', 'desktop-wgpu-filter'].includes(directory),
}));
const nativeBindings = overlays.filter(overlay => overlay.hasBindings);
const temporary = mkdtempSync(path.join(os.tmpdir(), 'openfl-flight-desktop-'));
// Cargo reads .cargo/config.toml from parent directories, so the dev profile tuning reaches the
// checkout below without patching Flight's Cargo.toml.
mkdirSync(path.join(temporary, '.cargo'));
copyFileSync(path.join(root, 'native/cargo-dev-profile.toml'), path.join(temporary, '.cargo/config.toml'));

try {
  await patchCrates();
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
  writeFileSync(profilePath, profile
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
  run(process.execPath, ['tools/native/build.mjs', ...host, '--profile', 'dev', '--hl-include', headers, ...networkArgs], checkout, cargoEnvironment);
  const archive = path.join(temporary, 'flight-desktop.zip');
  run(process.execPath, ['tools/package-haxelib.mjs', ...host, '--out', archive], checkout);
  // The staged archive is self-contained. Release the Cargo build tree first.
  rmSync(checkout, { recursive: true, force: true });
  mkdirSync(output, { recursive: true });
  run('unzip', ['-q', '-o', archive, '-d', output], temporary);
  for (const {directory, name} of nativeBindings) {
    copyFileSync(path.join(directory, `${name}.h`), path.join(output, 'native/include', `${name}.h`));
  }
} finally {
  rmSync(temporary, { recursive: true, force: true });
}

// Gives Cargo patched copies of crates.io sources through [patch.crates-io] in the same config file. Flight's
// Cargo.lock is patched to match (sdl3-src-lock.patch), so --locked builds accept them.
async function patchCrates() {
  const cargoHome = process.env.CARGO_HOME ?? path.join(os.homedir(), '.cargo');
  const cacheRoot = path.join(cargoHome, 'registry/cache');
  const crates = path.join(temporary, 'crates');
  mkdirSync(crates);
  const entries = [];
  for (const {name, version, checksum, patch} of nativeCratePatches) {
    const filename = `${name}-${version}.crate`;
    const cached = existsSync(cacheRoot)
      ? readdirSync(cacheRoot).map(index => path.join(cacheRoot, index, filename)).find(file => existsSync(file))
      : undefined;
    let archive = cached;
    if (!archive) {
      if (!network) throw new Error(`${filename} is not in Cargo's cache (${cacheRoot}); build once with --allow-network`);
      const response = await fetch(`https://static.crates.io/crates/${name}/${version}/download`);
      if (!response.ok) throw new Error(`Could not download ${filename} (${response.status})`);
      archive = path.join(crates, filename);
      writeFileSync(archive, Buffer.from(await response.arrayBuffer()));
    }
    const actual = createHash('sha256').update(readFileSync(archive)).digest('hex');
    if (actual !== checksum) throw new Error(`${filename} does not match the checksum Flight's Cargo.lock pins`);
    run('tar', ['-xzf', archive, '-C', crates], crates);
    const directory = path.join(crates, `${name}-${version}`);
    // The ceiling keeps git apply from treating an enclosing repository as the patch root.
    run('git', ['apply', path.join(root, patch)], directory, { ...process.env, GIT_CEILING_DIRECTORIES: crates });
    entries.push(`${name} = { path = ${JSON.stringify(directory)} }`);
  }
  if (entries.length > 0) appendFileSync(path.join(temporary, '.cargo/config.toml'), ['', '[patch.crates-io]', ...entries, ''].join('\n'));
}

function run(command, args, cwd, env = process.env) {
  const result = spawnSync(command, args, { cwd, env, stdio: 'inherit' });
  if (result.error) throw result.error;
  if (result.status !== 0) throw new Error(`${command} failed (${result.status ?? result.signal})`);
}
