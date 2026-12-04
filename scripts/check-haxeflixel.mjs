import assert from 'node:assert/strict';
import { spawn, spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { once } from 'node:events';
import {
  cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, realpathSync, symlinkSync, writeFileSync,
} from 'node:fs';
import { createServer } from 'node:http';
import path from 'node:path';

const repo = path.resolve(import.meta.dirname, '..');
const args = process.argv.slice(2);
if (args.length < 6 || args.length > 7 || (args[6] && !['html5', 'linux'].includes(args[6]))) {
  throw new Error('Usage: check-haxeflixel.mjs <flixel archive> <demos archive> <reference Lime> <reference OpenFL> <Flight haxelib> <output> [html5|linux]');
}
const [flixelArchive, demosArchive, limeReference, openflReference, flight, output] = args.slice(0, 6).map(value => path.resolve(value));
const targets = args[6] ? [args[6]] : ['html5', 'linux'];
const linuxRuntime = process.env.HAXEFLIXEL_LINUX_RUNTIME ?? 'cpp';
assert.ok(['cpp', 'hl'].includes(linuxRuntime), 'Linux runtime must be cpp or hl');
const pins = JSON.parse(readFileSync(path.join(repo, 'test/harness/vendored-sources.json'), 'utf8'));
const browser = path.join(repo, 'test/display-smoke/check-browser.mjs');
const native = path.join(repo, 'test/display-smoke/check-haxeflixel-native.sh');
const cases = ['Arcade/FlxInvaders', 'Platformers/Mode'];

verifyReference(limeReference, 'lime', '8.3.2');
verifyReference(openflReference, 'openfl', '9.5.2');
mkdirSync(output, { recursive: true });
const work = mkdtempSync(path.join(output, 'run-'));
const flixel = extract(flixelArchive, 'haxeflixel');
const demos = extract(demosArchive, 'haxeflixel-demos');
const openfl = path.join(work, 'candidate-openfl');
mkdirSync(openfl);
const candidateManifest = JSON.parse(readFileSync(path.join(repo, 'haxelib.json'), 'utf8'));
// Flixel requests the compatibility library using the existing openfl haxelib name.
writeFileSync(path.join(openfl, 'haxelib.json'), JSON.stringify({ ...candidateManifest, name: 'openfl', version: '9.5.2' }));
for (const file of [candidateManifest.classPath, 'include.xml', 'extraParams.hxml', 'run.n', 'assets', 'lib', 'templates', 'shared', 'native', 'scripts']) {
  if (file && existsSync(path.join(repo, file))) symlinkSync(path.join(repo, file), path.join(openfl, file));
}

const profiles = {
  reference: { lime: limeReference, openfl: openflReference, flixel },
  candidate: { lime: path.join(repo, 'lime-flight'), openfl, flixel, flight },
};
const setups = Object.fromEntries(Object.entries(profiles).map(([name, libraries]) => {
  const root = path.join(work, name);
  const registry = path.join(root, '.haxelib');
  mkdirSync(registry, { recursive: true });
  const temporary = path.join(root, 'tmp');
  mkdirSync(temporary);
  const env = { ...process.env, HAXELIB_PATH: registry };
  if (process.env.HXCPP_HAXELIB) libraries.hxcpp = path.resolve(process.env.HXCPP_HAXELIB);
  if (name === 'candidate') {
    env.LIME_TOOLS_SUPPORT = path.join(limeReference, 'src');
    for (const library of ['hxp', 'format']) {
      const archive = process.env[library.toUpperCase() + '_HAXELIB_ARCHIVE'];
      if (archive) {
        verifyArchive(archive, library);
        runSetup('haxelib', ['install', path.resolve(archive), '--quiet'], root, env);
      }
    }
  }
  for (const [library, location] of Object.entries(libraries)) {
    runSetup('haxelib', ['dev', library, location], root, env);
  }
  return [name, { root, env, temporary }];
}));

const results = [];
for (const target of targets) {
  for (const demo of cases) {
    const name = path.basename(demo);
    const reference = await check('reference', demo, target);
    const candidate = await check('candidate', demo, target);
    results.push({ name, target, ...(target === 'linux' ? { runtime: linuxRuntime } : {}), reference, candidate });
    console.log(target, name, 'reference', reference.result, 'candidate', candidate.result);
  }
}
writeFileSync(path.join(output, 'result.json'), JSON.stringify(results, null, 2) + '\n');
if (results.some(row => row.candidate.result !== 'PASS' || row.reference.result !== 'PASS')) process.exitCode = 1;

function extract(filename, name) {
  verifyArchive(filename, name);
  const directory = path.join(work, name);
  mkdirSync(directory);
  runSetup('tar', ['-xzf', filename, '--strip-components=1', '-C', directory], work);
  return directory;
}

function verifyArchive(filename, name) {
  assert.equal(createHash('sha256').update(readFileSync(filename)).digest('hex'), pins[name].sha256, `${name} archive checksum`);
}

function verifyReference(directory, name, version) {
  const manifest = JSON.parse(readFileSync(path.join(directory, 'haxelib.json'), 'utf8'));
  assert.equal(manifest.name, name);
  assert.equal(manifest.version, version);
  const source = realpathSync(path.join(directory, manifest.classPath || 'src', name));
  const files = readdirSync(source, { recursive: true, withFileTypes: true })
    .filter(entry => entry.isFile())
    .map(entry => path.relative(source, path.join(entry.parentPath, entry.name)).split(path.sep).join('/'))
    .sort();
  const digest = createHash('sha256').update(files.map(filename =>
    filename + '\0' + createHash('sha256').update(readFileSync(path.join(source, filename))).digest('hex')).join('\n')).digest('hex');
  const pin = readFileSync(path.join(repo, `test/harness/${name}-${version}-source.sha256`), 'utf8').trim();
  assert.equal(digest, pin, `${name} reference source digest`);
}

async function check(profile, demo, target) {
  const { root, env, temporary } = setups[profile];
  const name = path.basename(demo);
  const project = path.join(root, target, name);
  mkdirSync(path.dirname(project), { recursive: true });
  cpSync(path.join(demos, demo), project, { recursive: true });
  if (profile === 'candidate' && target === 'linux' && process.env.FLIGHT_DESKTOP_HAXELIB) {
    runSetup('haxelib', ['dev', 'flight', path.resolve(process.env.FLIGHT_DESKTOP_HAXELIB)], root, env);
  }
  const buildArgs = ['run', 'lime', 'build', target];
  if (target === 'linux' && linuxRuntime === 'hl') buildArgs.push('-hl');
  const build = await run('haxelib', buildArgs, project, { ...env, TMPDIR: temporary }, 600000);
  writeFileSync(path.join(project, 'gate-build.log'), build.text);
  const base = { logDirectory: path.relative(output, project) };
  if (build.code !== 0) {
    const result = /run\.(?:n|hxml)|run script|missing executable file/i.test(build.text)
      ? 'CLI unavailable' : 'build failure';
    return { ...base, result, detail: buildFailure(build.text) };
  }
  const exportTarget = target === 'linux' && linuxRuntime === 'hl' ? 'hl' : target;
  const bin = path.join(project, 'export', exportTarget, 'bin');
  const runtime = target === 'html5'
    ? await checkBrowser(bin, env, name)
    : await run('xvfb-run', ['-a', native, path.join(bin, name)], bin, env, 45000);
  writeFileSync(path.join(project, 'gate-runtime.log'), runtime.text);
  return { ...base, result: runtime.code === 0 ? 'PASS' : 'runtime failure',
    detail: runtime.code === 0 ? 'Rendered demo artwork' : runtime.text.trim().split('\n').slice(-3).join(' ') };
}

function buildFailure(text) {
  const lines = text.replace(/\x1b\[[0-9;]*m/g, '').trim().split('\n');
  const diagnostics = lines.filter(line =>
    /Error:|Type not found|does not define type|exceeded its .*timeout/.test(line) &&
    !/^\s*(at |throw new Error)/.test(line));
  return (diagnostics.length ? diagnostics : lines).slice(0, 4).join(' ');
}

async function checkBrowser(bin, env, name) {
  const mime = { '.html': 'text/html', '.js': 'application/javascript', '.mjs': 'application/javascript', '.json': 'application/json',
    '.css': 'text/css', '.png': 'image/png', '.woff': 'font/woff', '.wav': 'audio/wav', '.ogg': 'audio/ogg' };
  const server = createServer((request, response) => {
    try {
      const uri = new URL(request.url, 'http://127.0.0.1');
      const filename = path.resolve(bin, '.' + decodeURIComponent(uri.pathname));
      if (!filename.startsWith(bin + path.sep)) throw new Error('Outside app root');
      const contents = readFileSync(filename);
      response.setHeader('Content-Type', mime[path.extname(filename)] ?? 'application/octet-stream');
      response.end(contents);
    } catch {
      response.writeHead(404).end();
    }
  });
  server.listen(0, '127.0.0.1');
  try {
    await once(server, 'listening');
    return await run(process.execPath, [browser, `http://127.0.0.1:${server.address().port}/index.html`, '--haxeflixel', name], bin, env, 75000);
  } finally {
    server.close();
  }
}

function runSetup(command, args, cwd, env) {
  const result = spawnSync(command, args, { cwd, env, encoding: 'utf8' });
  if (result.status !== 0) throw new Error(result.error?.message || result.stderr || result.stdout || `${command} failed`);
}

function run(command, args, cwd, env, timeout) {
  return new Promise(resolve => {
    const child = spawn(command, args, { cwd, env, detached: true });
    let text = '';
    child.stdout.on('data', value => text += value);
    child.stderr.on('data', value => text += value);
    child.on('error', error => text += error.message + '\n');
    const timer = setTimeout(() => {
      text += `
${command} exceeded its ${timeout / 1000}s timeout.
`;
      if (!child.pid) return;
      try {
        process.kill(-child.pid, 'SIGKILL');
      } catch (error) {
        if (error.code !== 'ESRCH') throw error;
      }
    }, timeout);
    child.on('close', code => {
      clearTimeout(timer);
      resolve({ code, text });
    });
  });
}
