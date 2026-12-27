// The Flight desktop package an application links: Flight's library built with openfl-flight's native overlays and
// patches, from the registered flight-hx clone at the pinned commit.
//
//   node lime/tools/flight/flight-native.mjs [--flight <flight-hx>] [--hashlink] [--rebuild] [--prebuilt <dir>] [--answer <file>]
//
// Prints the package directory, or writes it to the --answer file. With --prebuilt (-Dflight_native=<dir>) it checks and uses that package. Otherwise it
// uses the cached build in lime/.native/<key> (ignored by Git), keyed by the pins, the overlay and patch sources, the
// build scripts and the platform, and builds it there when it is missing: Flight's release profile, stripped, as
// lime/tools/flight/build-flight-desktop.mjs builds it. --hashlink requires the HashLink adapter (flight.hdll), built against
// HashLink's headers in lime/native/hashlink. --rebuild builds it again even when it is cached. Progress goes to stderr, so stdout carries only
// the directory.
import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { chmodSync, existsSync, mkdirSync, readdirSync, readFileSync, renameSync, rmSync, statSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { flightHxCommit, flightPackageVersion, flightSourceCommit, nativeManifestPatches, nativeOverlayPatches } from './flight-pin.mjs';
import { ensureCMake, markCacheUsed, preflight, pruneUnusedCache } from './flight-toolchain.mjs';
import { hashLinkInclude, hashLinkRuntime } from './hashlink-runtime.mjs';

const host = path.resolve(import.meta.dirname, '../..');
const args = process.argv.slice(2);
const option = name => {
  const index = args.indexOf(name);
  return index < 0 ? undefined : args[index + 1];
};
const needHashLink = args.includes('--hashlink');
// The lime command that builds lime-flight's own Flight package on this machine
const rebuildCommand = `lime rebuild ${{ darwin: 'mac', win32: 'windows' }[process.platform] ?? 'linux'}`;

try {
  const prebuilt = option('--prebuilt');
  const directory = prebuilt ? checkPackage(path.resolve(prebuilt), needHashLink, 'The prebuilt Flight package (-Dflight_native)') : await ensure();
  // lime rebuild hl builds HashLink's runtime again too, as stock's rebuilds
  // its HashLink from its submodule
  if (needHashLink && args.includes('--rebuild')) await hashLinkRuntime({ rebuild: true });
  if (option('--answer')) writeFileSync(option('--answer'), directory + '\n');
  else process.stdout.write(directory + '\n');
} catch (error) {
  process.stderr.write(`${error.message}\n`);
  process.exit(1);
}

async function ensure() {
  const flight = path.resolve(option('--flight') ?? libraryPath('flight'));
  checkFlightHx(flight);
  // flight-hx's platform names (tools/native/host-profile.mjs): Flight's library builds for the machine the tools run on
  const platform = { linux: { x64: 'Linux64', arm64: 'LinuxArm64' }, darwin: { x64: 'Mac64', arm64: 'MacArm64' }, win32: { x64: 'Windows64' } }[process.platform]?.[process.arch];
  if (!platform) throw new Error(`lime-flight's tools build Flight's library on Linux (x64, arm64), macOS (x64, arm64) and Windows (x64); this is ${process.platform} ${process.arch}`);
  // HashLink's JIT (lime/native/hashlink/custom/jit.c, as Lime 8.4's) generates x86-64 only, and flight-hx builds no HashLink
  // adapter for arm64; on arm64 the application builds with hxcpp
  if (needHashLink && process.arch !== 'x64') throw new Error(`HashLink runs on x64 only (its JIT generates x86-64 code); on ${process.platform} ${process.arch}, build with hxcpp (lime build ${process.platform === 'darwin' ? 'mac' : 'linux'} without -hl)`);
  const hash = createHash('sha256');
  hash.update(JSON.stringify({ flightHxCommit, flightSourceCommit, flightPackageVersion, platform, nativeManifestPatches, nativeOverlayPatches }));
  // Flight's HashLink adapter compiles against HashLink's headers from lime/native/hashlink, so they key it too
  // On Linux SDL's backends compile against the vendored system headers (build-flight-desktop.mjs), so they key it too
  const systemHeaders = process.platform === 'linux' ? ['sdl-headers', 'audio-headers'].flatMap(name => files(path.join(host, 'native/thirdparty', name))) : [];
  for (const file of [...files(path.join(host, 'native/flight')), ...systemHeaders, path.join(hashLinkInclude, 'hl.h'), ...['build-flight-desktop.mjs', 'flight-native.mjs', 'flight-pin.mjs', 'flight-toolchain.mjs'].map(name => path.join(host, 'tools/flight', name))].sort()) {
    hash.update(path.relative(host, file) + '\0');
    hash.update(readFileSync(file));
  }
  const key = hash.digest('hex').slice(0, 16);
  if (args.includes('--key')) return key;
  const cache = path.join(host, '.native');
  const directory = path.join(cache, key);
  // --rebuild (lime rebuild linux) builds the package again even when it is cached
  const rebuild = args.includes('--rebuild');
  if (!rebuild && existsSync(path.join(directory, 'haxelib.json')) && (!needHashLink || hasHashLinkAdapter(directory))) {
    // A cached file that no longer matches the package's artifact manifest was changed after it was built; it is built
    // again rather than failing in flight-hx's check
    const changed = changedArtifact(directory);
    if (changed == null) {
      protect(directory);
      markCacheUsed(directory);
      return directory;
    }
    if (args.includes('--cached-only')) throw new Error(`The cached Flight desktop package at ${directory} has changed (${changed}); run ${rebuildCommand} to make it again.`);
    process.stderr.write(`The cached Flight desktop package at ${directory} has changed (${changed}); building it again.\n`);
  }
  // --cached-only: a command that builds nothing (lime display) takes the cached package or none
  if (args.includes('--cached-only')) throw new Error(`No cached Flight desktop package yet; run ${rebuildCommand} once to build it.`);

  const headers = hashLinkInclude;
  // Every tool is checked before anything compiles; CMake (SDL's source build only) is the pinned one, fetched once
  preflight({ hashLink: needHashLink });
  const cmake = await ensureCMake();
  mkdirSync(cache, { recursive: true });
  const building = `${directory}.building-${process.pid}`;
  rmSync(building, { recursive: true, force: true });
  const started = Date.now();
  process.stderr.write(`Building Flight's library for openfl-flight (${key}): Flight's release profile, which takes several minutes the first time.\n`);
  const result = spawnSync(process.execPath, [path.join(host, 'tools/flight/build-flight-desktop.mjs'), flight, headers ?? '-', building, '--allow-network', '--release'],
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
  protect(directory);
  if (existsSync(`${directory}.symbols`)) protect(`${directory}.symbols`);
  markCacheUsed(directory);
  // An earlier key's package is a stale pin or patch set, but a build still running may be using it: only packages
  // unused for two weeks go
  pruneUnusedCache(cache, name => /^[0-9a-f]{16}$/u.test(name), directory);
  process.stderr.write(`Built Flight's library in ${Math.round((Date.now() - started) / 1000)} s: ${directory}\n`);
  return directory;
}

// The first file of the package's artifact manifest (native/artifacts/<platform>.json) whose size or SHA-256 differs,
// or null when they all match
function changedArtifact(directory) {
  const artifacts = path.join(directory, 'native/artifacts');
  if (!existsSync(artifacts)) return 'native/artifacts';
  for (const name of readdirSync(artifacts).filter(name => name.endsWith('.json'))) {
    const manifest = JSON.parse(readFileSync(path.join(artifacts, name), 'utf8'));
    for (const entry of manifest.files ?? []) {
      const file = path.join(directory, entry.path);
      if (!existsSync(file) || statSync(file).size !== entry.size) return entry.path;
      if (entry.sha256 && createHash('sha256').update(readFileSync(file)).digest('hex') !== entry.sha256) return entry.path;
    }
  }
  return null;
}

// The cached package's files are read-only: applications get copies (stage-flight-runtime-file.mjs), so a step that
// writes to one fails instead of changing the cache every build shares. Its folders stay writable, so it can be
// replaced and removed.
function protect(directory) {
  for (const file of files(directory)) {
    const mode = statSync(file).mode;
    if (mode & 0o222) chmodSync(file, mode & ~0o222);
  }
}

// The registered flight-hx must be the pinned commit, with its Flight dependency rehydrated at the pinned source.
function checkFlightHx(flight) {
  const manifest = path.join(flight, 'haxelib.json');
  if (!existsSync(manifest)) throw new Error(`No flight-hx clone at ${flight}: run haxelib dev flight <flight-hx clone>`);
  const commit = git(flight, ['rev-parse', 'HEAD']);
  if (commit !== flightHxCommit) {
    throw new Error(`The registered flight-hx (${flight}) is at ${commit ?? 'an unknown commit'}; lime-flight needs ${flightHxCommit}. ` +
      `Run git -C ${flight} checkout ${flightHxCommit}, then npm ci and npm run rehydrate there.`);
  }
  if (!existsSync(path.join(flight, 'node_modules/esbuild'))) throw new Error(`flight-hx's npm packages are missing: run npm ci in ${flight}, then ${rebuildCommand}`);
  const source = git(path.join(flight, '.dependencies/flight'), ['rev-parse', 'HEAD']);
  if (source !== flightSourceCommit) {
    throw new Error(`flight-hx's Flight source (${flight}/.dependencies/flight) is at ${source ?? 'nothing'}; it needs ${flightSourceCommit}. Run npm run rehydrate in ${flight}.`);
  }
}

function checkPackage(directory, hashLink, what) {
  const manifestPath = path.join(directory, 'haxelib.json');
  if (!existsSync(manifestPath)) throw new Error(`${what} at ${directory} is not a Flight package (no haxelib.json). Remove -Dflight_native to use the one lime builds, or run ${rebuildCommand}.`);
  const manifest = JSON.parse(readFileSync(manifestPath, 'utf8'));
  if (manifest.name !== 'flight' || manifest.version !== flightPackageVersion) {
    throw new Error(`${what} at ${directory} is ${manifest.name} ${manifest.version}; lime-flight needs its own build of flight ${flightPackageVersion}. Remove -Dflight_native to use the one lime builds, or run ${rebuildCommand}.`);
  }
  const provenancePath = path.join(directory, 'generated/externs/provenance.json');
  const provenance = existsSync(provenancePath) ? JSON.parse(readFileSync(provenancePath, 'utf8')) : null;
  if (provenance?.source?.commit !== flightSourceCommit) {
    throw new Error(`${what} at ${directory} was built from Flight ${provenance?.source?.commit ?? 'unknown'}; lime-flight needs ${flightSourceCommit}. Remove -Dflight_native to use the one lime builds, or run ${rebuildCommand}.`);
  }
  // From flight-hx 0.8.0 the clone's own provenance lists the desktop features too; only lime-flight's composed
  // package records the openfl-desktop patch it is built with.
  if (!provenance.source?.patches?.some(patch => patch.path === 'patches/flight/openfl-desktop.patch')) {
    throw new Error(`${what} at ${directory} is a standard Flight package. lime-flight runs only on its own Flight build ` +
      `(Flight with lime-flight's patches and native overlays, one Flight per process), never the standard Flight binary. ` +
      `Remove -Dflight_native to use the one lime builds, or run ${rebuildCommand}.`);
  }
  if (hashLink && !hasHashLinkAdapter(directory)) throw new Error(`${what} at ${directory} has no HashLink adapter (flight.hdll). Run ${rebuildCommand} -hl.`);
  return directory;
}

// Flight strips the staged library (strip --strip-unneeded from flight-hx e03e3d5); this strip is then a no-op, as a release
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
      // build-flight-desktop.mjs keeps the symbols before Flight strips the library (flight-hx e03e3d5); only a
      // library it left unstripped is kept here.
      if (keepSymbols && !existsSync(path.join(symbols, `${entry.path}.debug`))) {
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


