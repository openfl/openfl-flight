import { copyFileSync, linkSync, mkdtempSync, realpathSync, renameSync, rmSync } from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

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
