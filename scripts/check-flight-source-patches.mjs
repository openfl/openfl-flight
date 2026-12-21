import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, rmSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { flightHxCommit, flightSourceCommit, nativeCratePatches, nativeManifestPatches, nativeOverlayPatches, webSourcePatches } from './flight-source-patches.mjs';

const [flightHxPath] = process.argv.slice(2);
if (!flightHxPath) throw new Error('Pass the pinned Flight-hx checkout.');
const flightHx = path.resolve(flightHxPath);
const openfl = path.resolve(import.meta.dirname, '..');
const git = (directory, ...args) => execFileSync('git', args, { cwd: directory, encoding: 'utf8' });
const manifest = JSON.parse(readFileSync(path.join(flightHx, 'patches/flight/manifest.json'), 'utf8'));
const { resolveDependency } = await import(pathToFileURL(path.join(flightHx, 'scripts/dependencyLock.mjs')));
const { directory, commit } = resolveDependency(flightHx, 'flight');
if (git(flightHx, 'rev-parse', 'HEAD').trim() !== flightHxCommit || git(flightHx, 'status', '--porcelain').trim() ||
    commit !== flightSourceCommit || manifest.sourceCommit !== commit ||
    git(directory, 'rev-parse', 'HEAD').trim() !== commit || git(directory, 'status', '--porcelain').trim()) {
  throw new Error('Flight-hx and Flight must be clean and match the OpenFL patch pins.');
}

const temporary = mkdtempSync(path.join(os.tmpdir(), 'openfl-flight-patch-check-'));
const checkout = path.join(temporary, 'flight');
try {
  git(temporary, 'clone', '--quiet', '--shared', directory, checkout);
  git(checkout, 'checkout', '--quiet', '--detach', commit);

  // The web bundler uses the clean source, while native starts with Flight-hx's producer manifest.
  for (const [, patch] of webSourcePatches) {
    apply(openfl, patch, true);
    git(checkout, 'apply', '--reverse', path.join(openfl, patch));
  }
  for (const patch of manifest.patches) apply(flightHx, patch, false);
  for (const patch of [...nativeManifestPatches.map(([filename]) => filename), ...nativeOverlayPatches]) {
    apply(openfl, patch, true);
  }

  // Crate patches apply to the pinned crates.io source, read from Cargo's download cache.
  const cacheRoot = path.join(process.env.CARGO_HOME ?? path.join(os.homedir(), '.cargo'), 'registry/cache');
  for (const {name, version, checksum, patch} of nativeCratePatches) {
    const filename = `${name}-${version}.crate`;
    const archive = existsSync(cacheRoot)
      ? readdirSync(cacheRoot).map(index => path.join(cacheRoot, index, filename)).find(file => existsSync(file))
      : undefined;
    if (!archive) {
      console.log(`SKIP crate patch ${patch}: ${filename} is not in Cargo's cache`);
      continue;
    }
    if (createHash('sha256').update(readFileSync(archive)).digest('hex') !== checksum)
      throw new Error(`${filename} does not match its pinned checksum`);
    const crates = path.join(temporary, 'crates');
    mkdirSync(crates, { recursive: true });
    execFileSync('tar', ['-xzf', archive, '-C', crates]);
    execFileSync('git', ['apply', '--check', path.join(openfl, patch)],
      { cwd: path.join(crates, `${name}-${version}`), env: { ...process.env, GIT_CEILING_DIRECTORIES: crates } });
    console.log(`PASS crate patch ${patch} @ ${name} ${version}`);
  }
} finally {
  rmSync(temporary, { recursive: true, force: true });
}

function apply(directory, filename, report) {
  const before = state();
  try {
    git(checkout, 'apply', path.join(directory, filename));
  } catch (error) {
    throw new Error(`Cannot apply ${filename} to Flight ${commit}`, { cause: error });
  }
  if (state() === before) throw new Error(`Patch did not modify Flight: ${filename}`);
  if (report) console.log(`PASS Flight source patch ${filename} @ ${commit}`);
}

function state() {
  git(checkout, 'add', '-N', '.');
  return git(checkout, 'diff', '--binary', 'HEAD');
}
