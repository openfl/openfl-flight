// The Flight desktop package an application links: Flight's library built with openfl-flight's native overlays and
// patches, from the registered flight-hx clone at the pinned commit.
//
//   node host/scripts/flight-native.mjs [--flight <flight-hx>] [--hashlink] [--rebuild] [--prebuilt <dir>] [--answer <file>]
//
// Prints the package directory, or writes it to the --answer file. With --prebuilt (-Dflight_native=<dir>) it checks and uses that package. Otherwise it
// uses the cached build in host/.native/<key> (ignored by Git), keyed by the pins, the overlay and patch sources, the
// build scripts and the platform, and builds it there when it is missing: Flight's release profile, stripped, as
// host/scripts/build-flight-desktop.mjs builds it. --hashlink requires the HashLink adapter (flight.hdll), which needs
// HashLink's headers. --rebuild builds it again even when it is cached. Progress goes to stderr, so stdout carries only
// the directory.
import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readdirSync, readFileSync, renameSync, rmSync, statSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { flightHxCommit, flightPackageVersion, flightSourceCommit, nativeManifestPatches, nativeOverlayPatches } from './flight-pin.mjs';
import { ensureCMake, preflight } from './flight-toolchain.mjs';

const host = path.resolve(import.meta.dirname, '..');
const args = process.argv.slice(2);
const option = name => {
  const index = args.indexOf(name);
  return index < 0 ? undefined : args[index + 1];
};
const needHashLink = args.includes('--hashlink');

try {
  const prebuilt = option('--prebuilt');
  const directory = prebuilt ? checkPackage(path.resolve(prebuilt), needHashLink, 'The prebuilt Flight package (-Dflight_native)') : await ensure();
  if (option('--answer')) writeFileSync(option('--answer'), directory + '\n');
  else process.stdout.write(directory + '\n');
} catch (error) {
  process.stderr.write(`${error.message}\n`);
  process.exit(1);
}

async function ensure() {
  const flight = path.resolve(option('--flight') ?? libraryPath('flight'));
  checkFlightHx(flight);
  const platform = { linux: 'Linux64', darwin: 'Mac64', win32: 'Windows64' }[process.platform];
  if (!platform || process.arch !== 'x64') throw new Error(`flighthost builds Flight's library on x64 Linux, macOS and Windows; this is ${process.platform} ${process.arch}`);
  const hash = createHash('sha256');
  hash.update(JSON.stringify({ flightHxCommit, flightSourceCommit, flightPackageVersion, platform, nativeManifestPatches, nativeOverlayPatches }));
  for (const file of [...files(path.join(host, 'native/flight')), ...['build-flight-desktop.mjs', 'flight-native.mjs', 'flight-typed-calls.mjs', 'flight-pin.mjs', 'flight-toolchain.mjs'].map(name => path.join(host, 'scripts', name))].sort()) {
    hash.update(path.relative(host, file) + '\0');
    hash.update(readFileSync(file));
  }
  const key = hash.digest('hex').slice(0, 16);
  if (args.includes('--key')) return key;
  const cache = path.join(host, '.native');
  const directory = path.join(cache, key);
  // --rebuild (lime rebuild linux, haxelib run flighthost rebuild) builds the package again even when it is cached
  const rebuild = args.includes('--rebuild');
  if (!rebuild && existsSync(path.join(directory, 'haxelib.json')) && (!needHashLink || hasHashLinkAdapter(directory))) return directory;
  // --cached-only: a command that builds nothing (lime display) takes the cached package or none
  if (args.includes('--cached-only')) throw new Error('No cached Flight desktop package yet; the first Linux build makes it.');

  const headers = hashLinkHeaders();
  if (needHashLink && !headers) {
    throw new Error('HashLink builds need HashLink\'s headers (hl.h) to build Flight\'s HashLink adapter. Install HashLink, or set ' +
      'HASHLINK_INCLUDE to the directory holding hl.h.');
  }
  // Every tool is checked before anything compiles; CMake (SDL's source build only) is the pinned one, fetched once
  preflight({ hashLink: needHashLink });
  const cmake = await ensureCMake();
  mkdirSync(cache, { recursive: true });
  const building = `${directory}.building-${process.pid}`;
  rmSync(building, { recursive: true, force: true });
  const started = Date.now();
  process.stderr.write(`Building Flight's library for openfl-flight (${key}): Flight's release profile, which takes several minutes the first time.\n`);
  const result = spawnSync(process.execPath, [path.join(host, 'scripts/build-flight-desktop.mjs'), flight, headers ?? '-', building, '--allow-network', '--release'],
    { stdio: ['ignore', process.stderr, process.stderr], env: { ...process.env, CMAKE: cmake } });
  if (result.status !== 0) {
    rmSync(building, { recursive: true, force: true });
    throw new Error(`Building Flight's library failed (${result.status ?? result.signal}); the output above says why.`);
  }
  stripLibraries(building, `${building}.symbols`);
  checkPackage(building, needHashLink, 'The Flight package just built');
  rmSync(directory, { recursive: true, force: true });
  rmSync(`${directory}.symbols`, { recursive: true, force: true });
  renameSync(building, directory);
  if (existsSync(`${building}.symbols`)) renameSync(`${building}.symbols`, `${directory}.symbols`);
  // Keep only this build: an earlier key's package is a stale pin or patch set.
  for (const name of readdirSync(cache)) if (name !== key && name !== `${key}.symbols` && !name.includes('.building-')) rmSync(path.join(cache, name), { recursive: true, force: true });
  process.stderr.write(`Built Flight's library in ${Math.round((Date.now() - started) / 1000)} s: ${directory}\n`);
  return directory;
}

// The registered flight-hx must be the pinned commit, with its Flight dependency rehydrated at the pinned source.
function checkFlightHx(flight) {
  const manifest = path.join(flight, 'haxelib.json');
  if (!existsSync(manifest)) throw new Error(`No flight-hx clone at ${flight}: run haxelib dev flight <flight-hx clone>`);
  const commit = git(flight, ['rev-parse', 'HEAD']);
  if (commit !== flightHxCommit) {
    throw new Error(`The registered flight-hx (${flight}) is at ${commit ?? 'an unknown commit'}; openfl-flight needs ${flightHxCommit}. ` +
      `Run git -C ${flight} checkout ${flightHxCommit}, then npm ci and npm run rehydrate there.`);
  }
  if (!existsSync(path.join(flight, 'node_modules/esbuild'))) throw new Error(`flight-hx's npm packages are missing: run npm ci in ${flight}`);
  const source = git(path.join(flight, '.dependencies/flight'), ['rev-parse', 'HEAD']);
  if (source !== flightSourceCommit) {
    throw new Error(`flight-hx's Flight source (${flight}/.dependencies/flight) is at ${source ?? 'nothing'}; it needs ${flightSourceCommit}. Run npm run rehydrate in ${flight}.`);
  }
}

function checkPackage(directory, hashLink, what) {
  const manifestPath = path.join(directory, 'haxelib.json');
  if (!existsSync(manifestPath)) throw new Error(`${what} at ${directory} is not a Flight package (no haxelib.json)`);
  const manifest = JSON.parse(readFileSync(manifestPath, 'utf8'));
  if (manifest.name !== 'flight' || manifest.version !== flightPackageVersion) {
    throw new Error(`${what} at ${directory} is ${manifest.name} ${manifest.version}; openfl-flight needs flight ${flightPackageVersion}`);
  }
  const provenancePath = path.join(directory, 'generated/externs/provenance.json');
  const provenance = existsSync(provenancePath) ? JSON.parse(readFileSync(provenancePath, 'utf8')) : null;
  if (provenance?.source?.commit !== flightSourceCommit) {
    throw new Error(`${what} at ${directory} was built from Flight ${provenance?.source?.commit ?? 'unknown'}; openfl-flight needs ${flightSourceCommit}`);
  }
  if (!provenance.nativeHost?.defines?.includes('FLIGHT_HOST_WINIT')) throw new Error(`${what} at ${directory} is not a desktop build`);
  if (hashLink && !hasHashLinkAdapter(directory)) throw new Error(`${what} at ${directory} has no HashLink adapter (flight.hdll)`);
  return directory;
}

// Flight strips debug sections from the staged library (strip -S); the symbol table goes as well, as a release
// library ships, and the artifact manifest records the new sizes and checksums Flight-hx's native macro checks
// The package's libraries are stripped, as a release is. Their symbols are kept first, outside the package, in
// <package>.symbols/<library path>.debug (objcopy --only-keep-debug), for tools that need internal addresses, such as
// the gamepad fixture (test/display-smoke/check-native-gamepad.sh --symbols).
function stripLibraries(directory, symbols) {
  if (process.platform !== 'linux' || !run('strip', ['--version'])) return;
  const keepSymbols = run('objcopy', ['--version']);
  const manifests = path.join(directory, 'native/artifacts');
  if (!existsSync(manifests)) return;
  for (const name of readdirSync(manifests).filter(file => file.endsWith('.json'))) {
    const manifestPath = path.join(manifests, name);
    const manifest = JSON.parse(readFileSync(manifestPath, 'utf8'));
    for (const entry of manifest.files) {
      if (!/\.(so|hdll)$/u.test(entry.path)) continue;
      const file = path.join(directory, entry.path);
      if (keepSymbols) {
        const debug = path.join(symbols, `${entry.path}.debug`);
        mkdirSync(path.dirname(debug), { recursive: true });
        if (!run('objcopy', ['--only-keep-debug', file, debug])) throw new Error(`Could not keep the symbols of ${file}`);
      }
      if (!run('strip', ['--strip-unneeded', file])) throw new Error(`Could not strip ${file}`);
      const bytes = readFileSync(file);
      entry.size = bytes.length;
      entry.sha256 = createHash('sha256').update(bytes).digest('hex');
    }
    writeFileSync(manifestPath, JSON.stringify(manifest, null, 2) + '\n');
  }
}

function hasHashLinkAdapter(directory) {
  const ndll = path.join(directory, 'ndll');
  return existsSync(ndll) && readdirSync(ndll).some(platform => existsSync(path.join(ndll, platform, 'flight.hdll')));
}

// HASHLINK_INCLUDE, then beside the hl executable (FLIGHT_HL_RUNTIME or hl on the path: its include directory or its
// parent's, as HashLink's releases and Lime's bundled copy lay it out), then the system include directories.
function hashLinkHeaders() {
  const candidates = [];
  if (process.env.HASHLINK_INCLUDE) candidates.push(process.env.HASHLINK_INCLUDE);
  const executable = process.env.FLIGHT_HL_RUNTIME ?? which('hl');
  if (executable) {
    const bin = path.dirname(realPath(executable));
    candidates.push(path.join(bin, 'include'), path.join(bin, '../include'), path.join(bin, '../include/hl'));
  }
  candidates.push('/usr/local/include', '/usr/include', '/opt/homebrew/include');
  return candidates.map(directory => path.resolve(directory)).find(directory => existsSync(path.join(directory, 'hl.h'))) ?? null;
}

function files(directory) {
  return readdirSync(directory).flatMap(name => {
    const file = path.join(directory, name);
    return statSync(file).isDirectory() ? files(file) : [file];
  });
}

function libraryPath(name) {
  const result = spawnSync('haxelib', ['libpath', name], { encoding: 'utf8' });
  if (result.status !== 0 || !result.stdout.trim()) throw new Error(`The ${name} haxelib is not registered: run haxelib dev ${name} <path>`);
  return result.stdout.trim();
}

function git(directory, gitArgs) {
  if (!existsSync(directory)) return null;
  const result = spawnSync('git', ['-C', directory, ...gitArgs], { encoding: 'utf8' });
  return result.status === 0 ? result.stdout.trim() : null;
}

function run(command, commandArgs) {
  const result = spawnSync(command, commandArgs, { encoding: 'utf8' });
  return !result.error && result.status === 0;
}

function which(command) {
  for (const directory of (process.env.PATH ?? '').split(path.delimiter)) {
    const candidate = path.join(directory, command);
    if (directory && existsSync(candidate)) return candidate;
  }
  return null;
}

function realPath(file) {
  const result = spawnSync('realpath', [file], { encoding: 'utf8' });
  return result.status === 0 ? result.stdout.trim() : file;
}
