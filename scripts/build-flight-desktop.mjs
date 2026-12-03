import { spawnSync } from 'node:child_process';
import { copyFileSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const [flightPath, hashLinkPath, packagePath, network] = process.argv.slice(2);
if (!flightPath || !hashLinkPath || !packagePath || (network && network !== '--allow-network')) {
  throw new Error('Usage: node scripts/build-flight-desktop.mjs <Flight-hx checkout> <HashLink headers> <output directory> [--allow-network]');
}

const flight = path.resolve(flightPath);
const headers = path.resolve(hashLinkPath);
const output = path.resolve(packagePath);
const overlays = ['desktop-bitmap', 'desktop-dialog', 'desktop-filters', 'desktop-input', 'desktop-gamepad', 'desktop-graphics', 'desktop-keyboard', 'desktop-locale', 'desktop-scene', 'desktop-shape-rasterizer', 'desktop-text', 'desktop-text-canvas', 'desktop-tiles', 'desktop-window'].map(directory => ({
  directory: path.resolve(import.meta.dirname, '../native', directory),
  name: `openfl_${directory.replaceAll('-', '_')}`,
  hasBindings: directory !== 'desktop-shape-rasterizer',
}));
const nativeBindings = overlays.filter(overlay => overlay.hasBindings);
const temporary = mkdtempSync(path.join(os.tmpdir(), 'openfl-flight-desktop-'));

try {
  const checkout = path.join(temporary, 'flight-hx');
  run('git', ['clone', '--quiet', '--shared', flight, checkout]);
  run('git', ['checkout', '--quiet', '--detach', 'b3a8d979db12cfc592d23488f2b74899c5e3ede9'], checkout);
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
  const wgpuBlend = readFileSync(path.resolve(import.meta.dirname, '../native/desktop-tiles/wgpu-subtract.patch'), 'utf8').trimEnd();
  const shapeCommands = readFileSync(path.resolve(import.meta.dirname, '../native/desktop-graphics/shape-command-numbers.patch'), 'utf8').trimEnd();
  const winitAlpha = readFileSync(path.resolve(import.meta.dirname, '../native/desktop-window/winit-surface-alpha.patch'), 'utf8').trimEnd();
  writeFileSync(path.join(checkout, patchName), [...patch, ...bridgeFiles, wgpuBlend, shapeCommands, winitAlpha, ''].join('\n'));
  const manifestPath = path.join(checkout, 'patches/flight/manifest.json');
  const manifest = JSON.parse(readFileSync(manifestPath, 'utf8'));
  for (const [source, destination] of [
    ['desktop-filters/gl-cache-color.patch', 'patches/flight/openfl-desktop-cache-color.patch'],
    ['desktop-keyboard/winit-focus-keys.patch', 'patches/flight/openfl-winit-focus-keys.patch'],
    ['desktop-text/flight-wrap.patch', 'patches/flight/openfl-text-wrap.patch'],
    ['desktop-text-canvas/flight-canvas.patch', 'patches/flight/openfl-desktop-text-canvas.patch'],
  ]) {
    copyFileSync(path.resolve(import.meta.dirname, '../native', source), path.join(checkout, destination));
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
  run(process.execPath, ['tools/externs/generate.mjs', ...host, ...networkArgs], checkout);
  run(process.execPath, ['tools/native/build.mjs', ...host, '--profile', 'dev', '--hl-include', headers, ...networkArgs], checkout);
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

function run(command, args, cwd) {
  const result = spawnSync(command, args, { cwd, stdio: 'inherit' });
  if (result.error) throw result.error;
  if (result.status !== 0) throw new Error(`${command} failed (${result.status ?? result.signal})`);
}
