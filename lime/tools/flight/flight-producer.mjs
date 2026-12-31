// The flight-hx tree lime-flight builds Flight from. The registered flight haxelib is either a flight-hx clone at
// flightHxCommit (a dev checkout, used as it is) or the flight release installed from lib.haxe.org, which carries the
// Haxe bindings and Flight's standard binaries but not flight-hx's build tools or Flight's source. For a release, lime
// fetches flight-hx at flightHxTag into its cache once, with git, and rehydrates Flight's source there with flight-hx's
// own script; its tools need its npm packages there too, installed with npm ci: TypeScript (the extern generator, for
// every native build) and esbuild (the html5 bundler).
//
// Either way the bindings Haxe compiles (lib/ and generated/externs) are checked by content against
// flightBindingsHash, never by the version string alone, and so is the fetched copy.
import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, readdirSync, readFileSync, renameSync, rmSync } from 'node:fs';
import path from 'node:path';
import { flightBindingsHash, flightHxCommit, flightHxRepository, flightHxTag, flightPackageVersion, flightSourceCommit } from './flight-pin.mjs';
import { nativeCache } from './flight-toolchain.mjs';

/** sha256 over lib/ and generated/externs: each file's path, a NUL, its bytes and a NUL, in sorted path order */
export function bindingsHash(flight) {
  const hash = createHash('sha256');
  for (const top of ['lib', 'generated/externs']) {
    for (const file of sortedFiles(path.join(flight, top))) {
      hash.update(path.relative(flight, file).split(path.sep).join('/') + '\0');
      hash.update(readFileSync(file));
      hash.update('\0');
    }
  }
  return hash.digest('hex');
}

/**
 * The flight-hx tree to build from, for the registered flight haxelib at `flight`.
 * fetch: may clone and rehydrate the cached copy (a build), or only use one already there (lime display).
 * web: the html5 bundler, which needs esbuild besides TypeScript.
 */
export function flightProducer(flight, { fetch = false, web = false, rebuildCommand }) {
  checkFlightBindings(flight);
  if (existsSync(path.join(flight, '.git'))) {
    checkClone(flight, web, `the registered flight-hx clone (${flight})`);
    return flight;
  }
  // Keyed by the bindings' content hash, so a later flight version never reuses this copy
  const producer = path.join(nativeCache(), `flight-hx-${flightBindingsHash.slice(0, 16)}`);
  const problem = cloneProblem(producer, web);
  if (problem == null) return producer;
  if (!fetch) throw new Error(`lime-flight's copy of flight-hx ${flightHxTag} at ${producer} is not ready (${problem}); run ${rebuildCommand} once.`);
  fetchProducer(producer, web);
  checkClone(producer, web, `lime-flight's copy of flight-hx ${flightHxTag} (${producer})`);
  return producer;
}

// The registered flight haxelib, clone or release, must hold flight-hx 0.8.0's bindings byte for byte
export function checkFlightBindings(flight) {
  const manifestPath = path.join(flight, 'haxelib.json');
  if (!existsSync(manifestPath)) throw new Error(`No flight haxelib at ${flight}: run haxelib install flight ${flightPackageVersion}`);
  const manifest = JSON.parse(readFileSync(manifestPath, 'utf8'));
  const hash = existsSync(path.join(flight, 'lib')) ? bindingsHash(flight) : null;
  if (manifest.name !== 'flight' || hash !== flightBindingsHash) {
    const found = `${manifest.name} ${manifest.version}${hash == null ? ', no lib/' : manifest.version === flightPackageVersion ? ', with different bindings' : ''}`;
    throw new Error(`The registered flight haxelib (${flight}) is ${found}; lime-flight needs flight ${flightPackageVersion} ` +
      `(flight-hx ${flightHxCommit}). Run haxelib install flight ${flightPackageVersion} and haxelib set flight ${flightPackageVersion}, ` +
      `or check out ${flightHxTag} in your flight-hx clone.`);
  }
}

function cloneProblem(directory, web) {
  if (!existsSync(path.join(directory, '.git'))) return 'not fetched';
  if (git(directory, ['rev-parse', 'HEAD']) !== flightHxCommit) return `not at ${flightHxCommit}`;
  const source = git(path.join(directory, '.dependencies/flight'), ['rev-parse', 'HEAD']);
  if (source !== flightSourceCommit) return `Flight's source is at ${source ?? 'nothing'}, not ${flightSourceCommit}`;
  const missing = missingPackage(directory, web);
  if (missing) return `no npm packages (${missing})`;
  return null;
}

// TypeScript generates the externs for every native build; esbuild bundles an html5 build
function missingPackage(directory, web) {
  if (!existsSync(path.join(directory, 'node_modules/typescript'))) return 'typescript';
  if (web && !existsSync(path.join(directory, 'node_modules/esbuild'))) return 'esbuild';
  return null;
}

function checkClone(directory, web, what) {
  const commit = git(directory, ['rev-parse', 'HEAD']);
  if (commit !== flightHxCommit) {
    throw new Error(`${what} is at ${commit ?? 'an unknown commit'}; lime-flight needs ${flightHxCommit} (${flightHxTag}). ` +
      `Run git -C ${directory} checkout ${flightHxTag}, then npm run rehydrate there.`);
  }
  const source = git(path.join(directory, '.dependencies/flight'), ['rev-parse', 'HEAD']);
  if (source !== flightSourceCommit) {
    throw new Error(`${what}: Flight's source (.dependencies/flight) is at ${source ?? 'nothing'}; it needs ${flightSourceCommit}. Run npm run rehydrate in ${directory}.`);
  }
  const missing = missingPackage(directory, web);
  if (missing) throw new Error(`${what} has no npm packages (${missing}): run npm ci in ${directory}.`);
}

function fetchProducer(producer, web) {
  const fetching = `${producer}.fetching-${process.pid}`;
  rmSync(fetching, { recursive: true, force: true });
  try {
    if (!existsSync(path.join(producer, '.git'))) {
      process.stderr.write(`Fetching flight-hx ${flightHxTag} and Flight's source for lime-flight's Flight build into ${producer} (once).\n`);
      fetchOrExplain(['clone', '--quiet', '--depth', '1', '--branch', flightHxTag, flightHxRepository, fetching],
        `flight-hx ${flightHxTag} (commit ${flightHxCommit}) from ${flightHxRepository}`, producer);
      if (git(fetching, ['rev-parse', 'HEAD']) !== flightHxCommit) throw new Error(`${flightHxRepository} tag ${flightHxTag} is not ${flightHxCommit}`);
      if (bindingsHash(fetching) !== flightBindingsHash) throw new Error(`${flightHxRepository} at ${flightHxTag} does not hold the bindings lime-flight pins`);
      rmSync(producer, { recursive: true, force: true });
      renameSync(fetching, producer);
    }
    // flight-hx's own script: a shallow git fetch of Flight at the commit dependencies.lock.json pins
    if (git(path.join(producer, '.dependencies/flight'), ['rev-parse', 'HEAD']) !== flightSourceCommit) {
      const result = spawnSync(process.execPath, ['scripts/rehydrate.mjs'], { cwd: producer, stdio: ['ignore', process.stderr, process.stderr] });
      if (result.status !== 0) {
        throw new Error(offline(`Flight's source (commit ${flightSourceCommit}) from https://github.com/flighthq/flight, which flight-hx's ` +
          `npm run rehydrate fetches into ${path.join(producer, '.dependencies/flight')}`, producer));
      }
    }
    if (missingPackage(producer, true)) {
      const npm = process.platform === 'win32' ? 'npm.cmd' : 'npm';
      process.stderr.write(`Installing flight-hx's npm packages (TypeScript, esbuild) in ${producer} (once).\n`);
      const result = spawnSync(npm, ['ci', '--no-audit', '--no-fund'], { cwd: producer, stdio: ['ignore', process.stderr, process.stderr], shell: process.platform === 'win32' });
      if (result.error?.code === 'ENOENT') throw new Error(`lime-flight needs npm (with Node) to install flight-hx's TypeScript and esbuild once; install npm, then build again.`);
      if (result.status !== 0) throw new Error(`npm ci in ${producer} failed (${result.status ?? result.signal}); the output above says why.`);
    }
  } finally {
    rmSync(fetching, { recursive: true, force: true });
  }
}

// git, with the network failure turned into one error that says what lime-flight was fetching and how to build without it
function fetchOrExplain(gitArgs, what, producer) {
  const result = spawnSync('git', gitArgs, { stdio: ['ignore', process.stderr, process.stderr] });
  if (result.error) throw new Error(`git could not start (${result.error.message}); lime-flight needs Git to fetch ${what} once.`);
  if (result.status !== 0) throw new Error(offline(what, producer));
}

function offline(what, producer) {
  return `lime-flight could not fetch ${what}. It fetches this once, on the first build, into ${producer}. ` +
    `Without access to GitHub (offline, or behind a proxy Git does not use), clone flight-hx at its ${flightHxTag} tag where you can ` +
    `(git clone --branch ${flightHxTag} ${flightHxRepository}), run npm ci and npm run rehydrate in it, ` +
    `then register that clone in place of the release with haxelib dev flight <clone>; lime-flight uses a clone at the tag as it is.`;
}

function sortedFiles(directory) {
  if (!existsSync(directory)) return [];
  const result = [];
  for (const entry of readdirSync(directory, { withFileTypes: true }).sort((a, b) => (a.name < b.name ? -1 : a.name > b.name ? 1 : 0))) {
    const full = path.join(directory, entry.name);
    if (entry.isDirectory()) result.push(...sortedFiles(full));
    else if (entry.isFile()) result.push(full);
  }
  return result;
}

function git(directory, gitArgs) {
  if (!existsSync(directory)) return null;
  // GIT_DIR and the like from a calling git (a bisect, a hook) would point every call at that repository
  const env = Object.fromEntries(Object.entries(process.env).filter(([name]) => !name.startsWith('GIT_')));
  const result = spawnSync('git', ['-C', directory, ...gitArgs], { encoding: 'utf8', env });
  return result.status === 0 ? result.stdout.trim() : null;
}
