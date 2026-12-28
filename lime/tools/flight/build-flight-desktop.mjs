import { spawnSync } from 'node:child_process';
import { chmodSync, copyFileSync, cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { inflateRawSync } from 'node:zlib';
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
const overlays = ['compression', 'desktop-audio', 'desktop-audio-samples', 'desktop-bitmap', 'desktop-dialog', 'desktop-display', 'desktop-filters', 'desktop-input', 'desktop-gamepad', 'desktop-graphics', 'desktop-keyboard', 'desktop-scene', 'desktop-shape-rasterizer', 'desktop-stage3d-wgpu', 'desktop-text', 'desktop-text-canvas', 'desktop-tiles', 'desktop-video', 'desktop-wgpu-display', 'desktop-wgpu-filter', 'desktop-window',
].map(directory => ({
  directory: path.resolve(import.meta.dirname, '../../native/flight', directory),
  name: `openfl_${directory.replaceAll('-', '_')}`,
  hasBindings: !['desktop-shape-rasterizer', 'desktop-wgpu-display', 'desktop-wgpu-filter'].includes(directory),
}));
const nativeBindings = overlays.filter(overlay => overlay.hasBindings);
// The flight-ffi feature the overlay patch adds for what the overlays need beyond Flight's full profile.
const overlayFeature = 'openfl-desktop-overlays';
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
  // Flight's default full host profile carries every host section the overlays use. Stage3D on WGPU also
  // loads naga IR modules, so the overlays add one flight-ffi feature that enables wgpu's naga-ir (and, for
  // the dev Stage3D lane, nothing more: glsl-to-wgsl is already in Flight's native feature).
  const cargoPath = 'crates/flight-ffi/Cargo.toml';
  // The patch applies to Flight's own source, which flight-hx keeps under .dependencies/flight.
  const cargo = readFileSync(path.join(checkout, '.dependencies/flight', cargoPath), 'utf8').split('\n');
  const featuresAt = cargo.indexOf('[features]');
  if (featuresAt < 0) throw new Error('The pinned flight-ffi Cargo.toml has no [features] table');
  const featurePatch = [`diff --git a/${cargoPath} b/${cargoPath}`, `--- a/${cargoPath}`, `+++ b/${cargoPath}`,
    `@@ -${featuresAt + 1},2 +${featuresAt + 1},3 @@`, ' [features]', `+${overlayFeature} = ["wgpu/naga-ir"]`, ' ' + cargo[featuresAt + 1]];
  const patches = nativeOverlayPatches.map(filename => readFileSync(path.join(root, filename), 'utf8').replace(/\r?\n$/, ''));
  writeFileSync(path.join(checkout, patchName), [...patch, ...bridgeFiles, ...featurePatch, ...patches, ''].join('\n'));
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

  // From flight-hx e03e3d5 Flight strips the staged libraries with --strip-unneeded, which drops the symbol table the
  // gamepad fixture reads SDL's internal addresses from. Keep each library's symbols first (objcopy --only-keep-debug)
  // and put them beside the package as <package>.symbols/<library path>.debug, as lime-flight's release cache does.
  const stripPosition = 'function stripShared(filename) {\n';
  const builderWithSymbols = readFileSync(buildPath, 'utf8');
  if (!builderWithSymbols.includes(stripPosition)) throw new Error('The pinned Flight-hx strip step changed');
  writeFileSync(buildPath, builderWithSymbols.replace(stripPosition, `${stripPosition}  if (process.platform === 'linux') {
    const kept = path.join(root, '.openfl-symbols', path.relative(outputRoot, filename) + '.debug');
    mkdirSync(path.dirname(kept), { recursive: true });
    const keep = spawnSync('objcopy', ['--only-keep-debug', filename, kept], { encoding: 'utf8' });
    if (keep.status !== 0) throw new Error(\`Could not keep the symbols of \${path.basename(filename)}: \${keep.stderr}\`);
  }
`));
  const host = ['--features', overlayFeature];
  const networkArgs = network ? [network] : [];
  const cargoEnvironment = { ...process.env, CARGO_INCREMENTAL: process.env.CARGO_INCREMENTAL ?? '0' };
  // Cargo runs in a temporary checkout and Flight strips staged Unix libraries.
  if (process.platform !== 'win32') cargoEnvironment.CARGO_PROFILE_DEV_DEBUG ??= '0';
  // SDL's Linux backends (X11, Wayland, GL, D-Bus, udev, PulseAudio, ALSA) build against the headers vendored in
  // lime/native/thirdparty/sdl-headers, so no -dev package, pkg-config or wayland-scanner is needed. The cmake crate
  // that builds SDL reads CMAKE_TOOLCHAIN_FILE; one already set is kept.
  if (process.platform === 'linux') cargoEnvironment.CMAKE_TOOLCHAIN_FILE ??= path.join(root, 'native/thirdparty/sdl-headers/toolchain.cmake');
  run(process.execPath, ['tools/externs/generate.mjs', ...host, ...networkArgs], checkout, cargoEnvironment);
  const hashLink = headers ? ['--hl-include', headers] : ['--without-hl'];
  run(process.execPath, ['tools/native/build.mjs', ...host, '--profile', cargoProfile, ...hashLink, ...networkArgs], checkout, cargoEnvironment);
  const archive = path.join(temporary, 'flight-desktop.zip');
  run(process.execPath, ['tools/package-haxelib.mjs', ...host, '--out', archive], checkout);
  const keptSymbols = path.join(checkout, '.openfl-symbols');
  if (existsSync(keptSymbols)) {
    rmSync(`${output}.symbols`, { recursive: true, force: true });
    cpSync(keptSymbols, `${output}.symbols`, { recursive: true });
  }
  // The staged archive is self-contained. Release the Cargo build tree first.
  rmSync(checkout, { recursive: true, force: true });
  mkdirSync(output, { recursive: true });
  // Unpacked here rather than by an unzip command, which the README does not ask for and a clean system lacks
  extractZip(archive, output);
  for (const {directory, name} of nativeBindings) {
    copyFileSync(path.join(directory, `${name}.h`), path.join(output, 'native/include', `${name}.h`));
  }
} finally {
  rmSync(temporary, { recursive: true, force: true });
}

/** Extracts a zip archive (stored or deflated entries, as Flight's package-haxelib.mjs writes them), keeping Unix modes **/
function extractZip(archive, output) {
  const data = readFileSync(archive);
  let end = data.length - 22;
  while (end >= 0 && data.readUInt32LE(end) !== 0x06054b50) end--;
  if (end < 0) throw new Error(`${archive} is not a zip archive`);
  const count = data.readUInt16LE(end + 10);
  let entry = data.readUInt32LE(end + 16);
  const root = path.resolve(output);
  for (let index = 0; index < count; index++) {
    if (data.readUInt32LE(entry) !== 0x02014b50) throw new Error(`${archive} has a damaged central directory`);
    const method = data.readUInt16LE(entry + 10);
    const compressedSize = data.readUInt32LE(entry + 20);
    const nameLength = data.readUInt16LE(entry + 28);
    const extraLength = data.readUInt16LE(entry + 30);
    const commentLength = data.readUInt16LE(entry + 32);
    const mode = data.readUInt32LE(entry + 38) >>> 16;
    const local = data.readUInt32LE(entry + 42);
    const name = data.toString('utf8', entry + 46, entry + 46 + nameLength);
    entry += 46 + nameLength + extraLength + commentLength;
    const inside = file => file === root || file.startsWith(root + path.sep);
    const target = path.resolve(root, name);
    if (path.isAbsolute(name) || /^[a-zA-Z]:|^[\\/]/.test(name) || !inside(target))
      throw new Error(`${archive}: entry ${name} is absolute or outside the package directory`);
    if (name.endsWith('/')) {
      mkdirSync(target, { recursive: true });
      continue;
    }
    const start = local + 30 + data.readUInt16LE(local + 26) + data.readUInt16LE(local + 28);
    const stored = data.subarray(start, start + compressedSize);
    const content = method === 0 ? stored : method === 8 ? inflateRawSync(stored) : null;
    if (content === null) throw new Error(`${archive} uses zip method ${method} for ${name}`);
    mkdirSync(path.dirname(target), { recursive: true });
    if ((mode & 0o170000) === 0o120000) {
      // A symbolic link: its content is the link's target, which must stay inside the package directory
      const link = content.toString('utf8');
      if (path.isAbsolute(link) || !inside(path.resolve(path.dirname(target), link)))
        throw new Error(`${archive}: entry ${name} links outside the package directory (${link})`);
      rmSync(target, { force: true });
      symlinkSync(link, target);
      continue;
    }
    writeFileSync(target, content);
    if (mode & 0o777) chmodSync(target, mode & 0o777);
  }
}

function run(command, args, cwd, env = process.env) {
  const result = spawnSync(command, args, { cwd, env, stdio: 'inherit' });
  if (result.error) throw result.error;
  if (result.status !== 0) throw new Error(`${command} failed (${result.status ?? result.signal})`);
}
