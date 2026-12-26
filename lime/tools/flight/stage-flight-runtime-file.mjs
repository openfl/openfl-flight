import assert from 'node:assert/strict';
import { chmodSync, constants, copyFileSync, mkdirSync, mkdtempSync, readFileSync, realpathSync, renameSync, rmSync, statSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

export function prepareFlightRuntimeMacro(sdk, classpath) {
  const directory = path.join(classpath, 'flight_hx');
  mkdirSync(directory, { recursive: true });
  // Keep compiler include paths anchored to the SDK and redirect deployment only.
  const source = readFileSync(path.join(sdk, 'lib/flight_hx/Native.hx'), 'utf8');
  const copy = 'if (Path.normalize(source) != Path.normalize(destination)) File.copy(source, destination);';
  assert.equal(source.split(copy).length, 2, 'Expected the pinned Flight native deployment macro');
  writeFileSync(path.join(directory, 'Native.hx'), source.replace(copy,
    'if (Sys.command("node", [Sys.getEnv("FLIGHTHOST_STAGE_RUNTIME"), source, destination]) != 0) '
    + 'Context.fatalError("Could not stage Flight native runtime file: " + source, Context.currentPos());'));
}

// Copies a file of Flight's cached package beside an application. It is never hard-linked: Lime's update step copies
// the package's ndll over the application's copy, which, as a link, truncated the cached file for every build
// (integration-d912a419). A reflink is used where the file system has them, and the copy is left writable, as the
// cache's files are read-only (flight-native.mjs).
export function stageFlightRuntimeFile(source, destination) {
  const directory = mkdtempSync(path.join(path.dirname(destination), '.flight-runtime-'));
  const staged = path.join(directory, path.basename(destination));
  try {
    copyFileSync(realpathSync(source), staged, constants.COPYFILE_FICLONE);
    chmodSync(staged, statSync(staged).mode | 0o200);
    // Replace the directory entry, so an earlier hard link from a cache staged by an older lime-flight is not written through
    renameSync(staged, destination);
  } finally {
    rmSync(directory, { recursive: true, force: true });
  }
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const [, , source, destination] = process.argv;
  stageFlightRuntimeFile(source, destination);
}
