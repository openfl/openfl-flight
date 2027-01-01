// lime-flight's flight-hx cache entry (lime/tools/flight/flight-producer.mjs) recovers on its own from every bad state:
//   killed: a fetch killed partway through rehydrate, then a build
//   untracked: an entry whose .dependencies/flight holds untracked files at another commit (the wedge integration found)
//   older: an entry complete in every way but the completion marker (a cache from the previous lime-flight)
//   concurrent: two cold builds at once both succeed and leave one complete entry
//   display: a no-fetch use (lime display) refuses an incomplete entry and uses a complete one
//   offline: with GitHub unreachable, the error is the one the previous lime-flight gave
// Each case uses its own empty cache (FLIGHT_NATIVE_CACHE through a LIME_CONFIG file) and needs GitHub, Git and npm.
//
// node test/flight-cache/check-producer-cache.mjs <released flight 0.8.0 haxelib dir> <work dir> [case ...]
import { spawn, spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { flightBindingsHash, flightSourceCommit } from '../../lime/tools/flight/flight-pin.mjs';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const producerModule = pathToFileURL(path.join(root, 'lime/tools/flight/flight-producer.mjs')).href;
const [flight, work, ...only] = process.argv.slice(2);
if (!flight || !work) throw new Error('usage: check-producer-cache.mjs <flight 0.8.0 haxelib> <work dir> [case ...]');
const entryName = `flight-hx-${flightBindingsHash.slice(0, 16)}`;

function setup(name) {
  const dir = path.resolve(work, name);
  rmSync(dir, { recursive: true, force: true });
  mkdirSync(path.join(dir, 'cache'), { recursive: true });
  writeFileSync(path.join(dir, 'config.xml'), `<config>\n<set name="FLIGHT_NATIVE_CACHE" value="${path.join(dir, 'cache')}"/>\n</config>\n`);
  return { dir, cache: path.join(dir, 'cache'), entry: path.join(dir, 'cache', entryName), env: { ...process.env, LIME_CONFIG: path.join(dir, 'config.xml') } };
}

const script = (fetch) => `import(${JSON.stringify(producerModule)}).then((m) => { try { ` +
  `console.log('PRODUCER ' + m.flightProducer(${JSON.stringify(flight)}, { fetch: ${fetch}, web: true, rebuildCommand: 'a lime build' })); } ` +
  `catch (e) { console.log('ERROR ' + e.message); process.exit(1); } });`;

// One build's use of the cache, in its own process
function use(c, { fetch = true, extraEnv = {} } = {}) {
  const result = spawnSync(process.execPath, ['--input-type=module', '-e', script(fetch)], { env: { ...c.env, ...extraEnv }, encoding: 'utf8' });
  return { status: result.status, out: result.stdout.trim(), err: result.stderr };
}

function useAsync(c) {
  return new Promise((resolve) => {
    const child = spawn(process.execPath, ['--input-type=module', '-e', script(true)], { env: c.env });
    let out = '';
    child.stdout.on('data', (d) => (out += d));
    child.stderr.on('data', () => {});
    child.on('close', (status) => resolve({ status, out: out.trim() }));
  });
}

function leftovers(c) {
  return readdirSync(c.cache).filter((name) => name !== entryName);
}

function assertComplete(c, label) {
  const marker = path.join(c.entry, '.git', 'lime-flight-complete');
  if (!existsSync(marker)) throw new Error(`${label}: no completion marker in ${c.entry}`);
  const head = spawnSync('git', ['-C', path.join(c.entry, '.dependencies/flight'), 'rev-parse', 'HEAD'], { encoding: 'utf8' }).stdout.trim();
  if (head !== flightSourceCommit) throw new Error(`${label}: Flight's source is at ${head}`);
  // The patch check needs a clean clone, so nothing lime-flight writes may land in its work tree
  const dirty = spawnSync('git', ['-C', c.entry, 'status', '--porcelain'], { encoding: 'utf8' }).stdout.trim();
  if (dirty) throw new Error(`${label}: the flight-hx clone is not clean: ${dirty}`);
  const rest = leftovers(c);
  if (rest.length) throw new Error(`${label}: left ${rest.join(', ')} in the cache`);
  return JSON.parse(readFileSync(marker, 'utf8'));
}

function expectOk(result, c, label) {
  if (result.status !== 0 || result.out !== `PRODUCER ${c.entry}`) throw new Error(`${label}: ${result.out || result.err}`);
}

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

const cases = {
  async killed() {
    const c = setup('killed');
    const child = spawn(process.execPath, ['--input-type=module', '-e', script(true)], { env: c.env, detached: true, stdio: 'ignore' });
    const fetching = path.join(c.cache, `${entryName}.fetching-${child.pid}`);
    // Partway through rehydrate: Flight's source directory exists but is not yet at its commit
    for (let i = 0; i < 6000 && !existsSync(path.join(fetching, '.dependencies/flight/.git')); i++) await sleep(50);
    if (!existsSync(path.join(fetching, '.dependencies/flight/.git'))) throw new Error('killed: rehydrate never started');
    process.kill(-child.pid, 'SIGKILL');
    await sleep(500);
    const before = readdirSync(c.cache);
    if (before.includes(entryName)) throw new Error('killed: an entry was in place before the fetch finished');
    const result = use(c);
    expectOk(result, c, 'killed');
    assertComplete(c, 'killed');
    return `killed during rehydrate (cache held ${before.join(', ')}); the next build fetched a complete entry and removed the abandoned directory`;
  },

  async untracked() {
    const c = setup('untracked');
    expectOk(use(c), c, 'untracked: first fetch');
    // The wedge: .dependencies/flight a shallow checkout at another commit, with untracked files where the pinned one has tracked ones
    const flightDir = path.join(c.entry, '.dependencies/flight');
    rmSync(flightDir, { recursive: true, force: true });
    mkdirSync(flightDir, { recursive: true });
    spawnSync('git', ['init', '-q', flightDir]);
    spawnSync('git', ['-C', flightDir, '-c', 'user.name=t', '-c', 'user.email=t@t', 'commit', '-q', '--allow-empty', '-m', 'other']);
    for (const file of ['.cargo/config.toml', '.claude/settings.json', 'package.json']) {
      mkdirSync(path.dirname(path.join(flightDir, file)), { recursive: true });
      writeFileSync(path.join(flightDir, file), 'untracked\n');
    }
    rmSync(path.join(c.entry, '.git', 'lime-flight-complete'));
    const result = use(c);
    expectOk(result, c, 'untracked');
    assertComplete(c, 'untracked');
    for (const file of ['.cargo/config.toml', '.claude/settings.json', 'package.json']) {
      const full = path.join(c.entry, '.dependencies/flight', file);
      if (existsSync(full) && readFileSync(full, 'utf8') === 'untracked\n') throw new Error(`untracked: the seeded ${file} survived`);
    }
    return 'seeded .dependencies/flight at another commit with untracked .cargo/config.toml, .claude/settings.json and package.json; the build replaced the entry';
  },

  async older() {
    const c = setup('older');
    expectOk(use(c), c, 'older: first fetch');
    rmSync(path.join(c.entry, '.git', 'lime-flight-complete'));
    const display = use(c, { fetch: false });
    if (display.status === 0 || !display.out.includes('no matching completion marker')) throw new Error(`older: display used an unmarked entry: ${display.out}`);
    expectOk(use(c), c, 'older');
    assertComplete(c, 'older');
    return `an entry without a marker is refused by a no-fetch use ("${display.out.slice(6, 120)}...") and fetched once more by a build`;
  },

  async display() {
    const c = setup('display');
    const empty = use(c, { fetch: false });
    if (empty.status === 0 || !empty.out.includes('not fetched')) throw new Error(`display: empty cache: ${empty.out}`);
    if (readdirSync(c.cache).length) throw new Error('display: a no-fetch use wrote to the cache');
    expectOk(use(c), c, 'display: build');
    expectOk(use(c, { fetch: false }), c, 'display: complete entry');
    return 'no-fetch use refuses an empty cache without writing, and uses the complete entry a build made';
  },

  async concurrent() {
    const c = setup('concurrent');
    const [a, b] = await Promise.all([useAsync(c), useAsync(c)]);
    expectOk(a, c, 'concurrent: first build');
    expectOk(b, c, 'concurrent: second build');
    const marker = assertComplete(c, 'concurrent');
    expectOk(use(c, { fetch: false }), c, 'concurrent: afterwards');
    return `two cold builds at once both returned ${c.entry}; one complete entry (${JSON.stringify(marker)})`;
  },

  async offline() {
    const c = setup('offline');
    // Git refuses https, as with no route to GitHub
    const result = use(c, { extraEnv: { GIT_ALLOW_PROTOCOL: 'file' } });
    if (result.status === 0) throw new Error('offline: fetched without the network');
    const expected = 'ERROR lime-flight could not fetch flight-hx 0.8.0 (commit ';
    if (!result.out.startsWith(expected) || !result.out.includes('haxelib dev flight <clone>')) throw new Error(`offline: ${result.out}`);
    if (readdirSync(c.cache).length) throw new Error(`offline: left ${readdirSync(c.cache).join(', ')}`);
    return result.out.slice(6);
  },
};

let failed = 0;
for (const name of only.length ? only : Object.keys(cases)) {
  const started = Date.now();
  try {
    const detail = await cases[name]();
    console.log(`PASS ${name} (${((Date.now() - started) / 1000).toFixed(0)} s): ${detail}`);
  } catch (error) {
    failed++;
    console.log(`FAIL ${name} (${((Date.now() - started) / 1000).toFixed(0)} s): ${error.message}`);
  }
}
process.exit(failed ? 1 : 0);
