import { spawnSync } from 'node:child_process';
import { copyFileSync, existsSync, mkdirSync, mkdtempSync, readFileSync, realpathSync, rmSync, writeFileSync } from 'node:fs';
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
        // A later patch applies on top of an earlier one that touched the same file
        const earlier = patchedSources.get(path.join(source, file));
        if (earlier != null) writeFileSync(target, earlier);
        else copyFileSync(path.join(source, file), target);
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
  // With flightModules, each @flighthq package stays an import of its own module (flightModules.path(specifier)) instead
  // of being bundled in, and the specifiers are collected in flightModules.used. The npm ESM runtimes use this so a page
  // holds one copy of each Flight package, and so of its module state (window and input registries, audio channels).
  function flightModuleResolver(flightModules) {
    return {
      name: 'openfl-flight-esm-modules',
      setup(builder) {
        builder.onResolve({ filter: /^@flighthq\// }, ({ path: specifier }) => {
          resolveFlightModule(specifier);
          flightModules.used.add(specifier);
          // The generated code imports every Flight package by namespace; an import nothing reads is dropped, as it was
          // when the package was bundled in, rather than kept as a bare import of the module
          return { path: flightModules.path(specifier), external: true, sideEffects: false };
        });
      },
    };
  }

  async function bundle({ entry, outfile, platform = 'browser', flightModules = null }) {
    const result = await build({
      entryPoints: [entry], outfile, bundle: true, format: 'esm', platform,
      treeShaking: true, metafile: true, logLevel: 'silent',
      plugins: flightModules ? [flightModuleResolver(flightModules), resolver] : [resolver],
    });
    // Stock OpenFL 9.5.2 ExternalInterface.call resolves the callee with js.Lib.eval(functionName), a
    // direct eval in the page's scope, as in Flash. That one site is expected; any other warning fails.
    const warnings = result.warnings.filter(warning => !(warning.id === 'direct-eval'
      && /\beval\(functionName\)/.test(warning.location?.lineText ?? '')));
    if (warnings.length) throw new Error(warnings.map(warning => warning.text).join('\n'));
    return result.metafile;
  }
  // Flight's sources as one module per file (<package>/<file>.js), for the npm ESM runtimes to share
  const packagesRoot = path.join(source, 'packages');
  function modulePath(filename) {
    const [name, src, ...rest] = path.relative(packagesRoot, filename).split(path.sep);
    if (src !== 'src' || !rest.length) throw new Error(`Not a Flight package source: ${filename}`);
    return `${name}/${rest.join('/').replace(/\.ts$/u, '.js')}`;
  }
  function resolveRelative(directory, specifier) {
    const base = path.resolve(directory, specifier.replace(/\.js$/u, '.ts'));
    const found = [base, `${base}.ts`, path.join(base, 'index.ts')].find(candidate => existsSync(candidate) && candidate.endsWith('.ts'));
    if (!found) throw new Error(`Unresolved Flight import ${specifier} from ${directory}`);
    return found;
  }
  bundle.flightModulePath = specifier => modulePath(resolveFlightModule(specifier));
  // Every module the given @flighthq specifiers reach, as [path, contents], each compiled alone with its imports
  // rewritten to the other modules' relative paths
  bundle.writeFlightModules = async function (specifiers) {
    const pending = specifiers.map(resolveFlightModule);
    const written = new Map();
    while (pending.length) {
      const filename = pending.pop();
      const target = modulePath(filename);
      if (written.has(target)) continue;
      const imports = {
        name: 'openfl-flight-esm-module-imports',
        setup(builder) {
          builder.onResolve({ filter: /.*/ }, ({ path: specifier, kind, resolveDir }) => {
            if (kind === 'entry-point') return undefined;
            let resolved;
            if (specifier.startsWith('@flighthq/')) resolved = resolveFlightModule(specifier);
            else if (specifier.startsWith('.')) resolved = resolveRelative(resolveDir, specifier);
            else throw new Error(`Flight source ${filename} imports ${specifier}, which is not a Flight module`);
            pending.push(resolved);
            let relative = path.posix.relative(path.posix.dirname(target), modulePath(resolved));
            if (!relative.startsWith('.')) relative = `./${relative}`;
            return { path: relative, external: true, sideEffects: false };
          });
        },
      };
      const result = await build({
        entryPoints: [filename], bundle: true, format: 'esm', platform: 'browser', write: false,
        logLevel: 'silent', plugins: [imports, resolver],
      });
      if (result.warnings.length) throw new Error(result.warnings.map(warning => warning.text).join('\n'));
      written.set(target, result.outputFiles[0].text);
    }
    return written;
  };
  return bundle;
}
