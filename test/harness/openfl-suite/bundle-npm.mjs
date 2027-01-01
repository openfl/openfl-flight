import { existsSync, readFileSync } from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { flightHxTree } from '../../../scripts/flight-hx-tree.mjs';

const [flightArg, packageRoot, entry] = process.argv.slice(2);
// The registered flight haxelib (a release has no node_modules) resolves to the Flight tree the npm build bundled with
const flightHx = flightHxTree(path.resolve(flightArg));
const metadata = JSON.parse(readFileSync(path.join(packageRoot, 'package.json'), 'utf8'));
if (metadata.name !== 'openfl' || metadata.version !== '9.5.2') {
  throw new Error('Use the built OpenFL 9.5.2 npm package');
}
const { build } = await import(pathToFileURL(path.join(flightHx, 'node_modules/esbuild/lib/main.js')));
const modules = path.join(packageRoot, 'lib-esm/openfl');
if (!existsSync(modules)) throw new Error('The OpenFL package has no ESM modules');
await build({
  entryPoints: [entry], outfile: path.join(path.dirname(entry), 'app.mjs'), bundle: true,
  format: 'esm', platform: 'browser',
  plugins: [{
    name: 'openfl-npm-esm',
    setup(builder) {
      builder.onResolve({ filter: /^openfl\// }, ({ path: specifier }) => {
        const subpath = specifier.slice('openfl/'.length);
        if (!/^[a-zA-Z0-9_]+(?:\/[a-zA-Z0-9_]+)*$/u.test(subpath)) {
          throw new Error(`Invalid OpenFL module path ${specifier}`);
        }
        return { path: path.join(modules, `${subpath}.js`) };
      });
    },
  }],
});
