// A user build (lime build/test/rebuild, haxelib run flighthost, the macros and scripts they run, the launchers they
// write) takes its settings from the project, -D defines and Lime's config, as stock Lime does, not from environment
// variables of openfl-flight's own. This fails when a file on that path names one of the variables that were removed
// (review, 2026-12-25). Test and dev scripts keep theirs; they are not on this path.
//
//   node scripts/check-user-build-env.mjs
import { readdirSync, readFileSync, statSync } from 'node:fs';
import path from 'node:path';

const root = path.resolve(import.meta.dirname, '..');
const removed = [
  'FLIGHTHOST_ROOT', // the flighthost haxelib, or host/ beside lime/
  'FLIGHTHOST_NATIVE_CACHE', 'FLIGHTHOST_NATIVE_JOBS', // -D flighthost_native_cache/_jobs, or Lime config values
  'HAXEFLIXEL_LINK_NATIVE_RUNTIME', 'HAXEFLIXEL_NATIVE_RUNTIME_ROOT', // the HaxeFlixel gate's old staging hook
  'HASHLINK_INCLUDE', 'FLIGHT_HL_RUNTIME', // HashLink built from host/native/hashlink, or Lime's config value HL_PATH
];
// The variable a name appears as in code: Sys.getEnv("X"), process.env.X or process.env['X'], $X or ${X} in a script
const reads = name => new RegExp(`getEnv\\(\\s*["']${name}["']|process\\.env(\\.${name}\\b|\\[\\s*["']${name}["'])|\\$\\{?${name}\\b|environment\\.get\\(\\s*["']${name}["']`);
const userBuildPaths = ['lime/src', 'lime/tools', 'openfl/src', 'host/src', 'host/scripts', 'host/run'];
const extensions = new Set(['.hx', '.mjs', '.js', '.sh', '.hxml', '.xml']);

function files(directory) {
  return readdirSync(directory).flatMap(name => {
    const file = path.join(directory, name);
    if (statSync(file).isDirectory()) return name === 'node_modules' ? [] : files(file);
    return extensions.has(path.extname(name)) ? [file] : [];
  });
}

const found = [];
for (const file of userBuildPaths.flatMap(directory => files(path.join(root, directory)))) {
  const lines = readFileSync(file, 'utf8').split('\n');
  lines.forEach((line, index) => {
    for (const name of removed) if (reads(name).test(line)) found.push(`${path.relative(root, file)}:${index + 1}: ${name}`);
  });
}
if (found.length) {
  console.error(`A user build reads a removed environment variable:\n${found.join('\n')}`);
  process.exit(1);
}
console.log(`PASS no user build reads ${removed.join(', ')}`);
