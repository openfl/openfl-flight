import { gzipSync } from 'node:zlib';
import { spawnSync } from 'node:child_process';
import { copyFileSync, mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { withHaxeRuntime } from '../flight-esm-runtime.mjs';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const [flightArg, referenceArg, outputArg = path.join(root, 'build/npm/openfl')] = process.argv.slice(2);
if (!flightArg || !referenceArg) throw new Error('Usage: node scripts/npm/build.mjs <Flight-hx checkout> <extracted openfl@9.5.2> [output]');
const flight = path.resolve(flightArg);
const reference = path.resolve(referenceArg);
const output = path.resolve(outputArg);
const manifest = JSON.parse(readFileSync(path.join(reference, 'package.json'), 'utf8'));
if (manifest.name !== 'openfl' || manifest.version !== '9.5.2') throw new Error('Expected the OpenFL 9.5.2 npm reference');
if (run('git', ['rev-parse', 'HEAD'], flight).trim() !== 'b3a8d979db12cfc592d23488f2b74899c5e3ede9'
    || run('git', ['status', '--porcelain'], flight).trim()) throw new Error('Expected the clean, pinned Flight-hx checkout');

const packages = {
  geom: ['Matrix', 'Matrix3D', 'Point', 'Rectangle', 'Utils3D', 'Vector3D'],
  events: ['ErrorEvent', 'Event', 'EventDispatcher', 'EventPhase', 'IOErrorEvent', 'ProgressEvent', 'TextEvent', 'TimerEvent'],
  net: ['ObjectEncoding'],
  utils: ['AssetManifest', 'ByteArray', 'CompressionAlgorithm', 'Endian', 'Timer'],
};
const enumExports = new Set(['EventPhase', 'ObjectEncoding', 'CompressionAlgorithm', 'Endian']);
const types = Object.entries(packages).flatMap(([group, names]) => names.filter(name => !enumExports.has(name)).map(name => `openfl.${group}.${name}`));

const temporary = mkdtempSync(path.join(os.tmpdir(), 'openfl-npm-'));
try {
  const entry = path.join(temporary, 'entry.mjs');
  const runtime = path.join(temporary, 'flight-bundled.mjs');
  const { bundleFlightJs } = await import(pathToFileURL(path.join(flight, 'tools/esm/bundle.mjs')));
  const { build } = await import(pathToFileURL(path.join(flight, 'node_modules/esbuild/lib/main.js')));
  const reports = {};
  async function compile(name, keptTypes, exports, define) {
    run(process.env.HAXE_COMMAND ?? 'haxe', [
      '-cp', path.join(root, 'src'), '-cp', path.join(root, 'scripts/npm'),
      '-cp', path.join(flight, 'lib'), '--macro', 'flight_hx.Package.configure()',
      ...keptTypes.flatMap(type => ['--macro', `keep("${type}")`]),
      '-D', 'flight=0.6.0', '-D', 'flight_esm', '-D', 'openfl=9.5.2', '-D', 'openfljs',
      '-D', 'html5', '-D', 'js-enums-as-arrays', '-D', 'no-inline', '-dce', 'full', '--macro', 'EsmGenerator.use()',
      ...(define ? ['-D', define] : []), '-main', 'OpenFLNpm', '-js', entry,
    ], temporary);
    writeFileSync(entry, withHaxeRuntime(readFileSync(entry, 'utf8')) + exports);
    const metafile = await bundleFlightJs({ entry, outfile: runtime, platform: 'browser' });
    const limeInputs = Object.keys(metafile.inputs).filter(filename => /(?:^|[/\\])(?:lime|host-lime)(?:[/\\]|$)/iu.test(filename));
    if (limeInputs.length) throw new Error(`Lime inputs in ${name}: ${limeInputs.join(', ')}`);
    reports[name] = metafile;
  }
  await compile('umd', [...types, 'openfl.utils.Future'], '\nexport default $OpenFLNpm.api;\n');
  for (const minify of [false, true]) {
    const { outputFiles } = await build({
      entryPoints: [runtime], bundle: true, write: false, format: 'iife', globalName: 'openflExports',
      minify, logLevel: 'silent',
    });
    const umd = `(function(root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory();
  else if (typeof define === 'function' && define.amd) define([], factory);
  else root.openfl = factory();
})(globalThis, function() {
${outputFiles[0].text}
  const { Vector, ...groups } = openflExports.default;
  return Object.assign({ Vector }, groups, ...Object.values(groups));
});\n`;
    const filename = `dist/openfl${minify ? '.min' : ''}.js`;
    put(filename, umd);
    reports[filename] = { bytes: Buffer.byteLength(umd), gzip: gzipSync(umd).length };
  }

  const geometry = packages.geom;
  await compile('geom', geometry.map(name => `openfl.geom.${name}`),
    `\nexport const { ${geometry.join(', ')} } = $OpenFLNpm.api;\n`, 'npm_geom');
  put('dist/geom.mjs', readFileSync(runtime));
  await compile('byte-array', ['openfl.utils.ByteArray', 'openfl.utils.Future'],
    '\nexport const { ByteArray } = $OpenFLNpm.api;\nexport default ByteArray;\n', 'npm_byte_array');
  put('dist/byte-array.mjs', readFileSync(runtime));

  const rootExports = [];
  const declarations = new Set();
  for (const [group, names] of Object.entries(packages)) {
    put(`lib/openfl/${group}/index.js`, `module.exports = require('../../../dist/openfl.min.js').${group};\n`);
    put(`lib/openfl/${group}/index.d.ts`, names.map(name => `export { default as ${name} } from "./${name}";`).join('\n') + '\n');
    rootExports.push(`export * as ${group} from "./${group}";`, `export * from "./${group}";`);
    for (const name of names) {
      const subpath = `${group}/${name}`;
      const generatedPath = name === 'ByteArray' ? `${group}/ByteArrayData` : subpath;
      if (enumExports.has(name)) {
        put(`lib/openfl/${subpath}.js`, `Object.defineProperty(exports, "__esModule", { value: true });
exports.${name} = exports.default = require('../../../dist/openfl.min.js').${group}.${name};\n`);
      } else {
        put(`lib/openfl/${subpath}.js`, `module.exports = require('../../_gen/openfl/${generatedPath}.js');\n`);
      }
      put(`lib/_gen/openfl/${generatedPath}.js`, `Object.defineProperty(exports, "__esModule", { value: true });
exports.default = require('../../../../dist/openfl.min.js').${group}.${name};\n`);
      copyDeclarations(`lib/openfl/${subpath}.d.ts`, declarations);
      copy(`lib/openfl/${subpath}.as`);
    }
  }
  put('lib/openfl/Vector.js', "module.exports = require('../_gen/openfl/Vector.js');\n");
  put('lib/_gen/openfl/Vector.js', `Object.defineProperty(exports, "__esModule", { value: true });
exports.default = require('../../../dist/openfl.min.js').Vector;\n`);
  copyDeclarations('lib/openfl/Vector.d.ts', declarations);
  copy('lib/openfl/Vector.as');
  copy('lib/openfl/events/IEventDispatcher.as');
  for (const dependency of ['net/IDynamicPropertyOutput', 'net/IDynamicPropertyWriter', 'utils/Future', 'utils/IDataInput', 'utils/IDataOutput']) {
    copy(`lib/openfl/${dependency}.as`);
  }
  rootExports.push('export { default as Vector } from "./Vector";');
  put('lib/openfl/index.js', "module.exports = require('../../dist/openfl.min.js');\n");
  put('lib/openfl/index.d.ts', rootExports.join('\n') + '\n');
  copy('LICENSE.md');
  put('THIRD_PARTY_NOTICES.md', readFileSync(path.join(root, 'THIRD_PARTY_NOTICES.md')));
  put('package.json', JSON.stringify({
    name: 'openfl', version: '9.5.2', description: 'OpenFL 9.5.2 compatibility subset backed by Flight',
    license: 'MIT',
    main: 'dist/openfl.min.js', types: 'lib/openfl/index.d.ts', files: ['dist', 'lib', 'LICENSE.md', 'THIRD_PARTY_NOTICES.md'],
  }, null, 2) + '\n');
  put('dist/geom.d.mts', 'export * from "../lib/openfl/geom/index.js";\n');
  put('dist/byte-array.d.mts', `import ByteArrayModule = require("../lib/openfl/utils/ByteArray.js");
export declare const ByteArray: typeof ByteArrayModule.default;
export type ByteArray = InstanceType<typeof ByteArray>;
export default ByteArray;
`);
  mkdirSync(path.join(temporary, 'node_modules'));
  symlinkSync(output, path.join(temporary, 'node_modules/openfl'), 'junction');
  for (const [name, source] of Object.entries({
    geom: "import { Point } from 'openfl/dist/geom.mjs'; console.log(new Point(3, 4).length);",
    'byte-array': "import { ByteArray } from 'openfl/dist/byte-array.mjs'; console.log(new ByteArray().length);",
    combined: "import { Point } from 'openfl/dist/geom.mjs'; import { ByteArray } from 'openfl/dist/byte-array.mjs'; console.log(new Point(3, 4).length, new ByteArray().length);",
  })) {
    const result = await build({
      stdin: { contents: source, resolveDir: temporary }, bundle: true, write: false, minify: true, metafile: true,
    });
    const bytes = result.outputFiles[0].contents;
    reports[`consumer-${name}`] = { bytes: bytes.length, gzip: gzipSync(bytes).length, metafile: result.metafile };
  }
  put('bundle-report.json', JSON.stringify(reports, null, 2) + '\n');
  console.log(`Built OpenFL npm compatibility subset in ${output}`);
} finally {
  rmSync(temporary, { recursive: true, force: true });
}

function run(command, args, cwd) {
  const result = spawnSync(command, args, { cwd, encoding: 'utf8', maxBuffer: 32 * 1024 * 1024 });
  if (result.status !== 0) throw new Error(`${command} failed\n${result.error ?? ''}${result.stdout ?? ''}${result.stderr ?? ''}`);
  return result.stdout;
}

function put(filename, content) {
  const dest = path.join(output, filename);
  mkdirSync(path.dirname(dest), { recursive: true });
  writeFileSync(dest, content);
}

function copy(filename) {
  const dest = path.join(output, filename);
  mkdirSync(path.dirname(dest), { recursive: true });
  copyFileSync(path.join(reference, filename), dest);
}

function copyDeclarations(filename, seen) {
  if (seen.has(filename)) return;
  seen.add(filename);
  const source = readFileSync(path.join(reference, filename), 'utf8');
  put(filename, source);
  for (const [, specifier] of source.matchAll(/\bfrom\s+["'](\.\.?\/[^"']+)["']/gu)) {
    copyDeclarations(path.normalize(path.join(path.dirname(filename), specifier + '.d.ts')), seen);
  }
}
