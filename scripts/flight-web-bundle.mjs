import { spawnSync } from 'node:child_process';
import { copyFileSync, existsSync, mkdirSync, mkdtempSync, readFileSync, realpathSync, rmSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { flightSourceCommit, webPatch } from './flight-source-patches.mjs';

const layoutFile = 'packages/textlayout/src/textLayout.ts';
const layoutPatch = fileURLToPath(new URL('../' + webPatch, import.meta.url));

function git(args, directory) {
  const result = spawnSync('git', args, { cwd: directory, encoding: 'utf8' });
  if (result.status !== 0) throw new Error(result.error?.message ?? result.stderr.trim());
  return result.stdout.trim();
}

function readPatchedLayout(source) {
  const directory = mkdtempSync(path.join(os.tmpdir(), 'openfl-text-layout-'));
  try {
    mkdirSync(path.join(directory, path.dirname(layoutFile)), { recursive: true });
    copyFileSync(path.join(source, layoutFile), path.join(directory, layoutFile));
    // Keep git apply rooted here even when TMPDIR is inside the OpenFL checkout.
    git(['init', '--quiet'], directory);
    git(['apply', layoutPatch], directory);
    const patched = readFileSync(path.join(directory, layoutFile), 'utf8');
    if (patched === readFileSync(path.join(source, layoutFile), 'utf8')) throw new Error(`Flight web patch did not modify ${layoutFile}`);
    return patched;
  } finally {
    rmSync(directory, { recursive: true, force: true });
  }
}

export async function createOpenflFlightBundler(flightHx) {
  const { resolveDependency } = await import(pathToFileURL(path.join(flightHx, 'scripts/dependencyLock.mjs')));
  const { build } = await import(pathToFileURL(path.join(flightHx, 'node_modules/esbuild/lib/main.js')));
  const { directory, commit } = resolveDependency(flightHx, 'flight');
  const source = realpathSync(directory);
  if (commit !== flightSourceCommit || git(['rev-parse', 'HEAD'], source) !== commit || git(['status', '--porcelain'], source)) {
    throw new Error('Flight ESM source must be a clean checkout matching dependencies.lock.json');
  }

  // Resolve the SDK packages from the pinned checkout and substitute the
  // OpenFL-compatible layout source during bundling.
  const patchedLayout = readPatchedLayout(source);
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

  const layoutPath = path.join(source, layoutFile);
  const resolver = {
    name: 'openfl-flight-esm',
    setup(builder) {
      builder.onResolve({ filter: /^@flighthq\// }, ({ path: specifier }) => ({ path: resolveFlightModule(specifier) }));
      builder.onLoad({ filter: /[/\\]textLayout\.ts$/ }, ({ path: filename }) => {
        if (filename !== layoutPath) return;
        return { contents: patchedLayout, loader: 'ts', resolveDir: path.dirname(layoutPath) };
      });
    },
  };
  return async function bundle({ entry, outfile, platform = 'browser' }) {
    const result = await build({
      entryPoints: [entry], outfile, bundle: true, format: 'esm', platform,
      treeShaking: true, metafile: true, logLevel: 'silent', plugins: [resolver],
    });
    if (result.warnings.length) throw new Error(result.warnings.map(warning => warning.text).join('\n'));
    return result.metafile;
  };
}
