import { execFileSync } from 'node:child_process';
import { mkdtempSync, readFileSync, rmSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { flightHxCommit, flightHxTree, flightSourceCommit, nativeManifestPatches, nativeOverlayPatches, webSourcePatches } from './flight-source-patches.mjs';

const [flightHxPath] = process.argv.slice(2);
if (!flightHxPath) throw new Error('Pass the flight haxelib: the flight 0.8.0 release or a flight-hx clone at its tag.');
const flightHx = flightHxTree(path.resolve(flightHxPath));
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
  // Web patch paths are relative to lime/, whose tools hold the bundler that applies them.
  for (const [, patch] of webSourcePatches) {
    apply(path.join(openfl, 'lime'), patch, true);
    git(checkout, 'apply', '--reverse', path.join(openfl, 'lime', patch));
  }
  for (const patch of manifest.patches) apply(flightHx, patch, false);
  for (const patch of [...nativeManifestPatches.map(([filename]) => filename), ...nativeOverlayPatches]) {
    apply(path.join(openfl, 'lime'), patch, true);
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
