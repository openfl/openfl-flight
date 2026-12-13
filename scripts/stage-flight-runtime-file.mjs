import assert from 'node:assert/strict';
import { copyFileSync, linkSync, mkdirSync, mkdtempSync, readFileSync, realpathSync, renameSync, rmSync, writeFileSync } from 'node:fs';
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
    'if (Sys.command("node", [Sys.getEnv("HAXEFLIXEL_LINK_NATIVE_RUNTIME"), source, destination]) != 0) '
    + 'Context.fatalError("Could not stage Flight native runtime file: " + source, Context.currentPos());'));
}

export function stageFlightRuntimeFile(source, destination) {
  const directory = mkdtempSync(path.join(path.dirname(destination), '.flight-runtime-'));
  const staged = path.join(directory, path.basename(destination));
  try {
    const file = realpathSync(source);
    try {
      linkSync(file, staged);
    } catch (error) {
      if (error.code !== 'EXDEV') throw error;
      copyFileSync(file, staged);
    }
    // Replace the directory entry so a rebuild cannot write through an existing hardlink.
    renameSync(staged, destination);
  } finally {
    rmSync(directory, { recursive: true, force: true });
  }
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const [, , source, destination] = process.argv;
  const runtime = process.env.HAXEFLIXEL_NATIVE_RUNTIME_ROOT;
  stageFlightRuntimeFile(runtime ? path.join(runtime, path.basename(source)) : source, destination);
}
