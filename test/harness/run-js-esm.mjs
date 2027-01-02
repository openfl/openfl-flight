import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { withHaxeRuntime } from '../../lime/tools/flight/flight-esm-runtime.mjs';
import { createOpenflFlightBundler } from '../../lime/tools/flight/flight-web-bundle.mjs';
import { flightHxCommit as expectedFlight, flightHxTree, flightPackageVersion } from '../../scripts/flight-source-patches.mjs';

const adapter = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');

const options = new Map();
for (let index = 2; index < process.argv.length; index += 2) {
  const flag = process.argv[index];
  if (!['--flight-root', '--out-dir', '--package', '--scenario', '--browser'].includes(flag) || !process.argv[index + 1])
    throw new Error('Usage: node test/harness/run-js-esm.mjs --flight-root <checkout> [--out-dir <dir>] [--package <groups>] [--scenario <names>] [--browser <chromium executable>]');
  options.set(flag, process.argv[index + 1]);
}
const browser = options.get('--browser');
const output = path.resolve(adapter, options.get('--out-dir') ?? (browser ? 'build/test/harness-browser' : 'build/test/harness-esm'));
if (browser) {
  const { harnessBrowserProblem } = await import('./browser-host.mjs');
  const problem = harnessBrowserProblem(browser);
  if (problem) {
    console.error(problem);
    process.exit(2);
  }
}
if (!options.has('--flight-root') && !process.env.FLIGHT_HX_ROOT) throw new Error('Provide --flight-root or FLIGHT_HX_ROOT');
const flight = flightHxTree(path.resolve(options.get('--flight-root') ?? process.env.FLIGHT_HX_ROOT));

function run(command, args, cwd, logFile) {
  const result = spawnSync(command, args, { cwd, encoding: 'utf8', maxBuffer: 32 * 1024 * 1024 });
  if (logFile) writeFileSync(logFile, `${result.stdout ?? ''}${result.stderr ?? ''}`);
  if (result.status !== 0) throw new Error(`${command} ${args.join(' ')}\n${result.error ?? ''}${result.stdout ?? ''}${result.stderr ?? ''}`);
  return `${result.stdout}${result.stderr}`.trim();
}
if (run('git', ['rev-parse', 'HEAD'], flight) !== expectedFlight || run('git', ['status', '--porcelain'], flight))
  throw new Error(`Use a clean Flight-hx checkout at ${expectedFlight}`);
const haxe = process.env.HAXE_COMMAND ?? 'haxe';
const haxeVersion = run(haxe, ['--version'], adapter);
if (haxeVersion !== '4.3.7') throw new Error(`Expected Haxe 4.3.7; found ${haxeVersion}`);
if (!existsSync(path.join(flight, 'node_modules/esbuild')))
  throw new Error('Run npm ci in the Flight-hx checkout first');

mkdirSync(output, { recursive: true });
// A failed rebuild must not leave a previous passing report or executable behind.
for (const name of ['compile.log', 'consumer.mjs', 'bundle.mjs', 'metafile.json', 'run.log', 'result.json'])
  rmSync(path.join(output, name), { force: true });
const archive = path.join(output, 'flight-externs.zip');
run(process.execPath, [path.join(flight, 'tools/package-haxelib.mjs'), '--externs-only', '--out', archive], flight);
// Use the same extracted consumer-ZIP path as Flight's own ESM gate, never its dev classpath.
const { unpack } = await import(pathToFileURL(path.join(flight, 'tests/support/archive.mjs')).href);
const installParent = mkdtempSync(path.join(output, 'consumer-'));
const installed = path.join(installParent, 'installed');
unpack(readFileSync(archive), installed);
const manifest = JSON.parse(readFileSync(path.join(installed, 'haxelib.json'), 'utf8'));
if (manifest.name !== 'flight' || manifest.version !== flightPackageVersion) throw new Error('Unexpected installed Flight manifest');

// Expand this repository's simple, checked-in HXML syntax into absolute paths.
// Compilation then runs outside any local .haxelib, so the legacy pin is untouched.
function hxml(file, root) {
  const args = [];
  for (const source of readFileSync(file, 'utf8').split(/\r?\n/u)) {
    const line = source.trim();
    if (!line || line.startsWith('#')) continue;
    if (!line.startsWith('-')) {
      if (!line.endsWith('.hxml')) throw new Error(`Unsupported HXML include: ${line}`);
      args.push(...hxml(path.resolve(root, line), root));
      continue;
    }
    const match = /^(\S+)\s+(.+)$/u.exec(line);
    if (!match || !['-cp', '-lib', '-D', '-main', '-dce', '--macro', '-js'].includes(match[1]))
      throw new Error(`Unsupported HXML line: ${line}`);
    const [, flag, value] = match;
    if (flag === '-lib') {
      if (value !== 'flight') throw new Error(`Unexpected harness dependency: ${value}`);
      args.push('-cp', path.join(installed, manifest.classPath), '-D', `flight=${manifest.version}`,
        ...hxml(path.join(installed, 'extraParams.hxml'), installed));
    } else if (flag === '-cp') args.push(flag, path.resolve(root, value));
    else if (flag === '-D' && value === 'harness_node_esm' && browser) args.push(flag, 'harness_browser_esm');
    else if (flag === '-js') args.push(flag, path.join(output, 'consumer.mjs'));
    else if (flag === '-D' && value.startsWith('harness_package=') && (options.has('--package') || options.has('--scenario')))
      args.push(flag, `harness_package=${options.get('--package') ?? 'all'}`);
    else if (flag === '-D' && value.startsWith('harness_scenario=') && (options.has('--scenario') || options.has('--package')))
      args.push(flag, `harness_scenario=${options.get('--scenario') ?? 'all'}`);
    else args.push(flag, value);
  }
  return args;
}
const args = hxml(path.join(adapter, 'test/harness/compare-js-esm.hxml'), adapter);
// HARNESS_DEFINES adds defines for a diagnostic run, such as harness_stack
for (const define of (process.env.HARNESS_DEFINES ?? '').split(/[\s,]+/u).filter(Boolean)) args.push('-D', define);
const neutral = mkdtempSync(path.join(os.tmpdir(), 'openfl-flight-esm-'));
try {
  run(haxe, args, neutral, path.join(output, 'compile.log'));
} finally {
  rmSync(neutral, { recursive: true, force: true });
}
const bundleFlightJs = await createOpenflFlightBundler(flight);
const entry = path.join(output, 'consumer.mjs');
writeFileSync(entry, withHaxeRuntime(readFileSync(entry, 'utf8')));
const bundle = path.join(output, 'bundle.mjs');
const metafile = await bundleFlightJs({ entry, outfile: bundle, platform: browser ? 'browser' : 'node' });
const flightPackages = [...new Set([...readFileSync(entry, 'utf8').matchAll(/from "@flighthq\/([a-z0-9-]+)(?:\/[^"\n]+)?"/gu)]
  .map((match) => match[1]))];
for (const name of flightPackages) {
  if (!Object.keys(metafile.inputs).some((file) => file.replaceAll('\\', '/').includes(`/packages/${name}/src/`)))
    throw new Error(`Bundle did not include real Flight ${name} sources`);
}
writeFileSync(path.join(output, 'metafile.json'), JSON.stringify(metafile, null, 2) + '\n');

// Execute from the adapter root: fixture paths have exactly the same meaning as native compare.
let execution;
if (browser) {
  const { runBrowser, runBrowserCatalog } = await import('./browser-host.mjs');
  const run = options.get('--package') === 'all' && !options.has('--scenario') ? runBrowserCatalog : runBrowser;
  execution = await run(browser, adapter, output);
} else {
  execution = spawnSync(process.execPath, [bundle], { cwd: adapter, encoding: 'utf8', maxBuffer: 32 * 1024 * 1024 });
}
const log = `${execution.stdout ?? ''}${execution.stderr ?? ''}`;
writeFileSync(path.join(output, 'run.log'), log);
const scenarioResults = [...log.matchAll(/^(PASS|FAIL|BLOCKED) ([^\s:]+)/gmu)]
  .map((match) => ({ name: match[2], pass: match[1] === 'PASS', outcome: match[1].toLowerCase() }));
const report = {
  flightHxSha: expectedFlight,
  flightSource: JSON.parse(readFileSync(path.join(flight, 'dependencies.lock.json'), 'utf8')),
  archiveSha256: createHash('sha256').update(readFileSync(archive)).digest('hex'),
  installedPackage: installed, haxeVersion, nodeVersion: process.version,
  compilerArgs: args, bundle, flightPackages,
  scenarios: scenarioResults.map((scenario) => scenario.name),
  scenarioResults,
  pass: (log.match(/^PASS /gmu) ?? []).length,
  fail: (log.match(/^FAIL /gmu) ?? []).length,
  blocked: (log.match(/^BLOCKED /gmu) ?? []).length,
  exitCode: execution.status,
};
writeFileSync(path.join(output, 'result.json'), JSON.stringify(report, null, 2) + '\n');
process.stdout.write(log);
if (execution.error) throw execution.error;
if (execution.status !== 0) process.exit(execution.status ?? 1);
if (!report.pass) throw new Error('Node compare executed no scenarios');
process.stdout.write(`ESM harness artifacts: ${output}\n`);
