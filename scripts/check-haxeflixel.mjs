import assert from 'node:assert/strict';
import { spawn, spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { once } from 'node:events';
import {
  cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, realpathSync, symlinkSync, writeFileSync,
} from 'node:fs';
import { createServer } from 'node:http';
import path from 'node:path';
import { compareArtwork } from '../test/display-smoke/haxeflixel-artwork.mjs';

const repo = path.resolve(import.meta.dirname, '..');
const args = process.argv.slice(2, 8);
const options = process.argv.slice(8);
const expanded = options.includes('--expanded');
const targetOption = options.find(value => value !== '--expanded');
if (args.length !== 6 || options.length > 2 || (targetOption && !['html5', 'linux'].includes(targetOption))) {
  throw new Error('Usage: check-haxeflixel.mjs <flixel archive> <demos archive> <reference Lime> <reference OpenFL> <Flight haxelib> <output> [html5|linux] [--expanded]');
}
const [flixelArchive, demosArchive, limeReference, openflReference, flight, output] = args.map(value => path.resolve(value));
const targets = targetOption ? [targetOption] : ['html5', 'linux'];
const linuxRuntime = process.env.HAXEFLIXEL_LINUX_RUNTIME ?? 'cpp';
assert.ok(['cpp', 'hl'].includes(linuxRuntime), 'Linux runtime must be cpp or hl');
const pins = JSON.parse(readFileSync(path.join(repo, 'test/harness/vendored-sources.json'), 'utf8'));
const browser = path.join(repo, 'test/display-smoke/check-browser.mjs');
const native = path.join(repo, 'test/display-smoke/check-haxeflixel-native.sh');
const artworkNative = path.join(repo, 'test/display-smoke/check-haxeflixel-artwork-native.mjs');
const expandedCases = path.join(repo, 'test/display-smoke/haxeflixel-demos.json');
const requestedDemo = process.env.HAXEFLIXEL_DEMO;
const cases = (expanded ? JSON.parse(readFileSync(expandedCases, 'utf8'))
  : [{ demo: 'Arcade/FlxInvaders' }, { demo: 'Platformers/Mode' }])
  .filter(({ demo }) => !requestedDemo || demo === requestedDemo || path.basename(demo) === requestedDemo);
assert.ok(cases.length, `No HaxeFlixel demo matched ${requestedDemo}`);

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
const extraLibraries = {};
if (expanded) {
  for (const [name, variable] of [['flixel-ui', 'HAXEFLIXEL_UI_HAXELIB'], ['flixel-addons', 'HAXEFLIXEL_ADDONS_HAXELIB']]) {
    if (!process.env[variable]) continue;
    const location = path.resolve(process.env[variable]);
    const manifest = JSON.parse(readFileSync(path.join(location, 'haxelib.json'), 'utf8'));
    assert.equal(manifest.name, name, `${variable} haxelib`);
    extraLibraries[name] = location;
  }
}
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
  for (const [library, location] of Object.entries({ ...libraries, ...extraLibraries })) {
    runSetup('haxelib', ['dev', library, location], root, env);
  }
  return [name, { root, env, temporary }];
}));

const results = [];
for (const target of targets) {
  const runtimes = target === 'html5' ? ['web'] : expanded && !process.env.HAXEFLIXEL_LINUX_RUNTIME ? ['hl', 'cpp'] : [linuxRuntime];
  for (const runtime of runtimes) {
    for (const testcase of cases) {
      const name = path.basename(testcase.demo);
      const missing = (testcase.libraries ?? []).filter(library => !extraLibraries[library]);
      const reference = missing.length ? { result: 'setup failure', detail: `Missing ${missing.join(', ')}` }
        : await check('reference', testcase, target, runtime, 'sdl');
      const hosts = expanded && target === 'linux' ? ['sdl', 'winit'] : ['sdl'];
      for (const host of hosts) {
        const candidate = missing.length ? { result: 'setup failure', detail: reference.detail }
          : await check('candidate', testcase, target, runtime, host);
        const comparison = expanded && reference.result === 'PASS' && candidate.result === 'PASS'
          ? compareArtwork(reference.frame, candidate.frame, testcase) : undefined;
        results.push({ name, target, ...(target === 'linux' ? { runtime } : {}),
          ...(expanded ? { host: target === 'html5' ? 'browser' : host, comparison } : {}), reference, candidate });
        console.log(target, runtime, host, name, 'reference', reference.result, 'candidate', candidate.result,
          comparison ? `artwork ${comparison.result} (${(comparison.changedPixels * 100).toFixed(2)}%)` : '');
        writeFileSync(path.join(output, 'result.json'), JSON.stringify(results, null, 2) + '\n');
      }
    }
  }
}
if (results.some(row => row.candidate.result !== 'PASS' || row.reference.result !== 'PASS'
  || (expanded && row.comparison?.result !== 'PASS'))) process.exitCode = 1;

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

async function check(profile, testcase, target, runtime, host) {
  const { root, env, temporary } = setups[profile];
  const { demo } = testcase;
  const name = path.basename(demo);
  const route = expanded && target === 'linux' ? `${target}-${runtime}-${host}` : target;
  const project = path.join(root, route, name);
  mkdirSync(path.dirname(project), { recursive: true });
  cpSync(path.join(demos, demo), project, { recursive: true });
  if (profile === 'candidate') {
    const sdk = target === 'linux' && process.env.FLIGHT_DESKTOP_HAXELIB ? path.resolve(process.env.FLIGHT_DESKTOP_HAXELIB) : flight;
    runSetup('haxelib', ['dev', 'flight', sdk], root, env);
  }
  const buildArgs = ['run', 'lime', 'build', target];
  if (target === 'linux' && runtime === 'hl') buildArgs.push('-hl');
  if (host === 'winit') buildArgs.push('-Dopenfl_flight_winit');
  const command = ['haxelib', ...buildArgs];
  const storage = path.join(project, 'gate-data');
  mkdirSync(storage, { recursive: true });
  const childEnv = { ...env, TMPDIR: temporary, XDG_DATA_HOME: storage };
  writeFileSync(path.join(project, 'gate-command.txt'), command.join(' ') + '\n');
  const build = await run(command[0], command.slice(1), project, childEnv, 900000);
  writeFileSync(path.join(project, 'gate-build.log'), build.text);
  const base = { logDirectory: path.relative(output, project), command };
  if (build.code !== 0) {
    const result = /run\.(?:n|hxml)|run script|missing executable file/i.test(build.text)
      ? 'CLI unavailable' : 'build failure';
    return { ...base, result, detail: buildFailure(build.text) };
  }
  const exportTarget = target === 'linux' && runtime === 'hl' ? 'hl' : target;
  const bin = path.join(project, 'export', exportTarget, 'bin');
  const executable = path.join(bin, testcase.executable ?? name);
  const frame = path.join(project, 'gate-frame.png');
  const profileFile = path.join(project, 'gate-profile.json');
  if (expanded) writeFileSync(profileFile, JSON.stringify(testcase, null, 2) + '\n');
  const app = existsSync(executable) ? [executable] : runtime === 'hl' ? [process.env.FLIGHT_HL_RUNTIME ?? 'hl', 'hlboot.dat'] : [executable];
  const nativeArgs = expanded
    ? ['-a', '-s', '-screen 0 1280x960x24', process.execPath, artworkNative, profileFile, frame, ...app]
    : ['-a', native, executable];
  const launch = target === 'html5'
    ? await checkBrowser(bin, childEnv, name, expanded ? [profileFile, frame] : [])
    : await run('xvfb-run', nativeArgs, bin, childEnv, expanded ? 75000 : 45000);
  writeFileSync(path.join(project, 'gate-runtime.log'), launch.text);
  return { ...base, ...(expanded && existsSync(frame) ? { frame } : {}), result: launch.code === 0 ? 'PASS' : 'runtime failure',
    detail: launch.code === 0 ? 'Rendered demo artwork' : buildFailure(launch.text) };
}

function buildFailure(text) {
  const lines = text.replace(/\x1b\[[0-9;]*m/g, '').trim().split('\n');
  const diagnostics = lines.filter(line =>
    /Error:|Type not found|does not define type|exceeded its .*timeout/.test(line) &&
    !/^\s*(at |throw new Error)/.test(line));
  return (diagnostics.length ? diagnostics : lines).slice(0, 4).join(' ');
}

async function checkBrowser(bin, env, name, artwork) {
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
    return await run(process.execPath, [browser, `http://127.0.0.1:${server.address().port}/index.html`, '--haxeflixel', name, ...artwork], bin, env, 90000);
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
