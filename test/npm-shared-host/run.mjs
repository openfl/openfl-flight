// Bundles test/npm-shared-host/app.mjs against a built npm package's lib-esm modules, as an application's bundler
// would, and checks it in Chromium (check-browser.mjs --npm-shared-host).
// node test/npm-shared-host/run.mjs <flight-hx> <built npm package> <output directory>
import { copyFileSync, existsSync, mkdirSync } from 'node:fs';
import { spawnSync } from 'node:child_process';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { flightHxTree } from '../../scripts/flight-hx-tree.mjs';

const [flightArg, packageRoot, output] = process.argv.slice(2);
if (!output) throw new Error('Usage: run.mjs <flight-hx> <built npm package> <output directory>');
// The registered flight haxelib (a release has no node_modules) resolves to the Flight tree the npm build bundled with
const flightHx = flightHxTree(path.resolve(flightArg));
const modules = path.join(packageRoot, 'lib-esm/openfl');
if (!existsSync(modules)) throw new Error('The OpenFL package has no ESM modules');
const { build } = await import(pathToFileURL(path.join(flightHx, 'node_modules/esbuild/lib/main.js')));
mkdirSync(output, { recursive: true });
const result = await build({
  entryPoints: [path.join(import.meta.dirname, 'app.mjs')], outfile: path.join(output, 'app.mjs'), bundle: true,
  format: 'esm', platform: 'browser', metafile: true, logLevel: 'silent',
  plugins: [{
    name: 'openfl-npm-esm',
    setup(builder) {
      builder.onResolve({ filter: /^openfl\// }, ({ path: specifier }) => {
        const subpath = specifier.slice('openfl/'.length);
        if (!/^[a-zA-Z0-9_]+(?:\/[a-zA-Z0-9_]+)*$/u.test(subpath)) throw new Error(`Invalid OpenFL module path ${specifier}`);
        return { path: path.join(modules, `${subpath}.js`) };
      });
    },
  }],
});
// The page loads the display, input and media runtimes, and Flight's code only from the shared modules
const inputs = Object.keys(result.metafile.inputs);
for (const runtime of ['display', 'input', 'media', 'lime']) {
  if (!inputs.some(input => input.endsWith(`lib-esm/_gen/${runtime}.js`))) throw new Error(`The page does not load the ${runtime} runtime`);
}
copyFileSync(path.join(import.meta.dirname, 'index.html'), path.join(output, 'index.html'));
const check = spawnSync(process.execPath, [path.join(import.meta.dirname, '../flight-app/check-web.mjs'), output, '--npm-shared-host'], { stdio: 'inherit' });
process.exit(check.status ?? 1);
