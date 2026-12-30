import { spawnSync } from 'node:child_process';
import { copyFileSync, existsSync, mkdirSync, mkdtempSync, readFileSync, realpathSync, rmSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { flightSourceCommit, webSourcePatches } from './flight-pin.mjs';

function git(args, directory) {
  const result = spawnSync('git', args, { cwd: directory, encoding: 'utf8' });
  if (result.status !== 0) throw new Error(result.error?.message ?? result.stderr.trim());
  return result.stdout.trim();
}

function readPatchedSources(source) {
  const directory = mkdtempSync(path.join(os.tmpdir(), 'openfl-flight-web-'));
  try {
    // Keep git apply rooted here even when TMPDIR is inside the OpenFL checkout.
    git(['init', '--quiet'], directory);
    const patchedSources = new Map();
    for (const [paths, patch] of webSourcePatches) {
      const files = Array.isArray(paths) ? paths : [paths];
      for (const file of files) {
        const target = path.join(directory, file);
        mkdirSync(path.dirname(target), { recursive: true });
        copyFileSync(path.join(source, file), target);
      }
      git(['apply', fileURLToPath(new URL('../../' + patch, import.meta.url))], directory);
      for (const file of files) {
        const original = path.join(source, file);
        const patched = readFileSync(path.join(directory, file), 'utf8');
        if (patched === readFileSync(original, 'utf8')) throw new Error(`Flight web patch did not modify ${file}`);
        patchedSources.set(original, patched);
      }
    }
    return patchedSources;
  } finally {
    rmSync(directory, { recursive: true, force: true });
  }
}

// lime-flight's bundled JavaScript (Howler, pako) is only imported when Lime is in the build. Use
// LIME_FLIGHT_ROOT, the lime/ library in this repository, or the installed lime haxelib.
let limeSourceDirectory;
function limeSource() {
  if (limeSourceDirectory) return limeSourceDirectory;
  const sibling = fileURLToPath(new URL('../..', import.meta.url));
  let root = process.env.LIME_FLIGHT_ROOT ?? (existsSync(path.join(sibling, 'haxelib.json')) ? sibling : null);
  if (!root) {
    const result = spawnSync('haxelib', ['libpath', 'lime'], { encoding: 'utf8' });
    if (result.status !== 0) throw new Error('Cannot locate lime-flight: set LIME_FLIGHT_ROOT or install the lime haxelib');
    root = result.stdout.trim();
  }
  return limeSourceDirectory = path.join(root, 'src');
}

export async function createOpenflFlightBundler(flightHx) {
  const { resolveDependency } = await import(pathToFileURL(path.join(flightHx, 'scripts/dependencyLock.mjs')));
  const { build } = await import(pathToFileURL(path.join(flightHx, 'node_modules/esbuild/lib/main.js')));
  const { directory, commit } = resolveDependency(flightHx, 'flight');
  const source = realpathSync(directory);
  if (commit !== flightSourceCommit || git(['rev-parse', 'HEAD'], source) !== commit || git(['status', '--porcelain'], source)) {
    throw new Error('Flight ESM source must be a clean checkout matching dependencies.lock.json');
  }

  // Resolve the SDK packages from the pinned checkout and apply the OpenFL web patches.
  const patchedSources = readPatchedSources(source);
  const manifests = new Map();
  function resolveFlightModule(specifier) {
    const match = /^@flighthq\/([a-z0-9-]+)(?:\/([a-zA-Z0-9_./-]+))?$/u.exec(specifier);
    if (!match || match[2]?.split('/').includes('..')) throw new Error(`Invalid Flight import: ${specifier}`);
    const [, name, subpath] = match;
    const directory = path.join(source, 'packages', name);
    if (!manifests.has(name)) {
      const manifest = JSON.parse(readFileSync(path.join(directory, 'package.json'), 'utf8'));
      manifests.set(name, manifest.exports ?? {});
    }
    const exports = manifests.get(name)[subpath ? './' + subpath : '.'];
    const entry = typeof exports === 'string' ? exports : exports?.import ?? exports?.default;
    const file = entry?.replace(/^\.\/dist\//u, '').replace(/\.js$/u, '.ts') ?? `${subpath ?? 'index'}.ts`;
    const filename = path.join(directory, 'src', file);
    if (!existsSync(filename)) throw new Error(`Missing pinned Flight ESM entry: ${specifier} (${filename})`);
    return filename;
  }

  const resolver = {
    name: 'openfl-flight-esm',
    setup(builder) {
      // Lime's vendored libraries are UMD modules whose only side effect is the global they set for script tags: an
      // import nothing reads (a bound class's private extern, which the ESM generator imports whether used or not)
      // drops them, so a runtime that binds Lime's deflate does not carry its own pako
      builder.onResolve({ filter: /^@openfl\/lime-howler$/ }, () => ({
        path: path.join(limeSource(), 'lime/media/howlerjs/howler.min.js'), sideEffects: false,
      }));
      builder.onResolve({ filter: /^@openfl\/lime-pako$/ }, () => ({
        path: path.join(limeSource(), 'lime/_internal/format/pako.min.js'), sideEffects: false,
      }));
      builder.onResolve({ filter: /^@flighthq\// }, ({ path: specifier }) => ({ path: resolveFlightModule(specifier) }));
      builder.onLoad({ filter: /\.ts$/ }, ({ path: filename }) => {
        const contents = patchedSources.get(filename);
        if (contents === undefined) return;
        return { contents, loader: 'ts', resolveDir: path.dirname(filename) };
      });
    },
  };
  return async function bundle({ entry, outfile, platform = 'browser' }) {
    const result = await build({
      entryPoints: [entry], outfile, bundle: true, format: 'esm', platform,
      treeShaking: true, metafile: true, logLevel: 'silent', plugins: [resolver],
    });
    // Stock OpenFL 9.5.2 ExternalInterface.call resolves the callee with js.Lib.eval(functionName), a
    // direct eval in the page's scope, as in Flash. That one site is expected; any other warning fails.
    const warnings = result.warnings.filter(warning => !(warning.id === 'direct-eval'
      && /\beval\(functionName\)/.test(warning.location?.lineText ?? '')));
    if (warnings.length) throw new Error(warnings.map(warning => warning.text).join('\n'));
    return result.metafile;
  };
}
