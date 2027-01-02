import { spawn, spawnSync } from 'node:child_process';
import { mkdtempSync, readFileSync, readdirSync, rmSync } from 'node:fs';
import os from 'node:os';
import { createServer } from 'node:http';
import path from 'node:path';
import { browserGLArgs } from './browser-gl.mjs';

// The browser overlays (test/fixtures/**/*.browser.json) and the browser rows' expectations were captured in the
// distribution's Chromium package (Debian's chromium 159). Chrome for Testing resolves a missing font family and the
// default serif differently, and stock OpenFL 9.6.0's own results change with it (text/font-fallback: the missing
// family no longer measures as _serif; text/unmapped: the wrapped field breaks into three lines), so the harness runs
// only in the distribution's Chromium. Returns the reason a browser cannot run the harness, or null.
export function harnessBrowserProblem(command) {
  const result = spawnSync(command, ['--version'], { encoding: 'utf8', timeout: 60000 });
  const version = `${result.stdout ?? ''}`.trim().split('\n').pop() ?? '';
  if (version) console.log(`Harness browser: ${version}`);
  if (/Chrome for Testing/i.test(version)) {
    return `${command} is ${version}. The browser harness runs in the distribution's chromium package (the one its ` +
      'browser overlays were captured in): Chrome for Testing resolves missing and default font families differently, ' +
      'and stock OpenFL 9.6.0 itself then differs on text/font-fallback and text/unmapped. Install chromium ' +
      '(sudo apt-get install chromium) and pass it, or set CHROMIUM to it.';
  }
  return null;
}

export async function runBrowser(command, adapter, output, scenarios) {
  const fixtures = {};
  const root = path.join(adapter, 'test/fixtures');
  for (const entry of readdirSync(root, { recursive: true, withFileTypes: true })) {
    if (!entry.isFile() || !entry.name.endsWith('.json') || entry.parentPath === root) continue;
    const filename = path.join(entry.parentPath, entry.name);
    const key = path.relative(adapter, filename).split(path.sep).join('/');
    fixtures[key] = readFileSync(filename, 'utf8');
  }

  const data = JSON.stringify(fixtures).replaceAll('<', '\\u003c');
  const page = `<!doctype html><meta charset="utf-8">
<pre id="harness-log" data-exit="pending"></pre>
<script id="harness-fixtures" type="application/json">${data}</script>
<script type="module">
const log = document.getElementById('harness-log');
try {
  await import('./bundle.mjs');
} catch (error) {
  log.textContent += String(error) + '\\n';
  log.dataset.exit = '1';
}
</script>`;
  const bundle = readFileSync(path.join(output, 'bundle.mjs'));
  const server = createServer((request, response) => {
    const address = new URL(request.url, 'http://localhost');
    if (address.pathname === '/') {
      response.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' }).end(page);
    } else if (address.pathname === '/bundle.mjs') {
      response.writeHead(200, { 'Content-Type': 'text/javascript; charset=utf-8' }).end(bundle);
    } else {
      response.writeHead(404).end();
    }
  });
  await new Promise((resolve, reject) => server.listen(0, '127.0.0.1', resolve).once('error', reject));
  const profile = mkdtempSync(path.join(os.tmpdir(), 'openfl-fixture-browser-'));
  try {
    const address = new URL(`http://127.0.0.1:${server.address().port}/`);
    if (scenarios) address.searchParams.set('scenario', scenarios.join(','));
    const result = await dumpDom(command, address.href, profile);
    const match = /<pre id="harness-log" data-exit="([01]|pending)">([^]*?)<\/pre>/u.exec(result.stdout);
    const stdout = match?.[2].replace(/&(amp|lt|gt);/gu, (_, name) => ({ amp: '&', lt: '<', gt: '>' })[name]) ?? '';
    if (result.status !== 0 || !match || match[1] === 'pending') {
      return { status: 1, stdout: stdout + 'Browser did not complete the fixture comparison\n', stderr: result.stderr };
    }
    return { status: Number(match[1]), stdout };
  } finally {
    server.close();
    rmSync(profile, { recursive: true, force: true });
  }
}

/** Runs a full catalog in independent batches so a stalled case cannot hide the rest. */
export async function runBrowserCatalog(command, adapter, output) {
  const inventory = await runBrowser(command, adapter, output, [':list']);
  const names = [...inventory.stdout.matchAll(/^SCENARIO (\S+)$/gmu)].map((match) => match[1]);
  if (inventory.status !== 0 || names.length === 0) return inventory;

  const results = new Map();
  async function compare(scenarios) {
    const result = await runBrowser(command, adapter, output, scenarios);
    // A failure's differing paths follow its line, indented; they stay with it
    let last = null;
    for (const line of result.stdout.split('\n')) {
      const item = /^(PASS|FAIL|BLOCKED) ([^\s:]+)/u.exec(line);
      if (item && scenarios.includes(item[2])) {
        results.set(item[2], line);
        last = item[2];
      } else if (last && line.startsWith('  ') && results.get(last).startsWith('FAIL ')) {
        results.set(last, results.get(last) + '\n' + line);
      } else {
        last = null;
      }
    }
    const unfinished = scenarios.filter((name) => !results.has(name));
    if (unfinished.length === 0) return;
    if (scenarios.length === 1) {
      results.set(unfinished[0], `FAIL ${unfinished[0]}: Browser did not finish the comparison`);
      return;
    }
    const split = Math.ceil(unfinished.length / 2);
    await compare(unfinished.slice(0, split));
    if (split < unfinished.length) await compare(unfinished.slice(split));
  }

  const batches = [];
  for (let index = 0; index < names.length; index += 12) batches.push(names.slice(index, index + 12));
  await Promise.all([0, 1].map(async () => {
    while (batches.length > 0) await compare(batches.shift());
  }));
  const lines = names.map((name) => results.get(name));
  const pass = lines.filter((line) => line.startsWith('PASS ')).length;
  const blocked = lines.filter((line) => line.startsWith('BLOCKED ')).length;
  const fail = names.length - pass - blocked;
  // The browser's blockers are declared (ScenarioRegistration.browserBlocker) and listed in browser-blocked.json: the
  // catalog passes when nothing fails and the blocked set is exactly that list
  const listed = JSON.parse(readFileSync(path.join(adapter, 'test/harness/browser-blocked.json'), 'utf8')).blocked;
  const declared = Object.keys(listed);
  const blockedNames = lines.filter((line) => line.startsWith('BLOCKED ')).map((line) => /^BLOCKED ([^\s:]+)/u.exec(line)[1]);
  // Each blocked scenario's reason is the one the list gives
  const misreasoned = lines.filter((line) => line.startsWith('BLOCKED ')).map((line) => /^BLOCKED ([^\s:]+): (.*)$/u.exec(line))
    .filter((match) => match && Object.hasOwn(listed, match[1]) && listed[match[1]] !== match[2]).map((match) => match[1]);
  const unlisted = blockedNames.filter((name) => !declared.includes(name));
  const running = declared.filter((name) => !blockedNames.includes(name));
  const notes = [
    ...unlisted.map((name) => `BLOCKED ${name} is not in test/harness/browser-blocked.json`),
    ...running.map((name) => `${name} is in test/harness/browser-blocked.json but was not blocked: remove it from the list`),
    ...misreasoned.map((name) => `BLOCKED ${name} gives a reason other than test/harness/browser-blocked.json's`),
  ];
  return {
    status: fail > 0 || notes.length > 0 ? 1 : 0,
    stdout: lines.join('\n') + `\n${pass} passed, ${fail} failed, ${blocked} blocked (${declared.length} listed)\n` +
      notes.map((note) => note + '\n').join(''),
  };
}

// The current headless mode keeps Chromium's GPU stack, so WebGL2 is available. SwiftShader
// provides it on machines without a GPU. Where Chromium's GL needs an X display and none is
// set, the launch runs under xvfb-run when it is installed (HARNESS_BROWSER_XVFB=0 disables it).
function browserLaunch(command, args) {
  const wantXvfb = process.env.HARNESS_BROWSER_XVFB !== '0' && !process.env.DISPLAY && process.platform === 'linux';
  if (wantXvfb && spawnSync('xvfb-run', ['--help'], { stdio: 'ignore' }).error == null)
    return { command: 'xvfb-run', args: ['-a', command, ...args] };
  return { command, args };
}

function dumpDom(command, url, profile) {
  return new Promise((resolve, reject) => {
    const args = ['--headless=new', ...browserGLArgs, '--disable-dev-shm-usage', '--no-first-run', '--dump-dom',
      '--virtual-time-budget=10000', `--user-data-dir=${profile}`];
    if (process.env.HARNESS_CHROMIUM_NO_SANDBOX === '1') args.push('--no-sandbox');
    const launch = browserLaunch(command, [...args, url]);
    // A process group, so a timeout also ends Chromium and Xvfb under xvfb-run.
    const child = spawn(launch.command, launch.args, { stdio: ['ignore', 'pipe', 'pipe'], detached: true });
    let stdout = '';
    let stderr = '';
    child.stdout.setEncoding('utf8').on('data', chunk => { stdout += chunk; });
    child.stderr.setEncoding('utf8').on('data', chunk => { stderr += chunk; });
    const timer = setTimeout(() => {
      try { process.kill(-child.pid, 'SIGKILL'); } catch { child.kill('SIGKILL'); }
    }, 30000);
    child.once('error', error => { clearTimeout(timer); reject(error); });
    child.once('close', status => { clearTimeout(timer); resolve({ status, stdout, stderr }); });
  });
}
