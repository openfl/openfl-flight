import { spawn } from 'node:child_process';
import { mkdtempSync, readFileSync, readdirSync, rmSync } from 'node:fs';
import os from 'node:os';
import { createServer } from 'node:http';
import path from 'node:path';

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
    for (const line of result.stdout.split('\n')) {
      const item = /^(PASS|FAIL|BLOCKED) ([^\s:]+)/u.exec(line);
      if (item && scenarios.includes(item[2])) results.set(item[2], line);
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
  return {
    status: fail + blocked > 0 ? 1 : 0,
    stdout: lines.join('\n') + `\n${pass} passed, ${fail} failed, ${blocked} blocked\n`,
  };
}

function dumpDom(command, url, profile) {
  return new Promise((resolve, reject) => {
    const args = ['--headless', '--disable-dev-shm-usage', '--no-first-run', '--dump-dom', '--virtual-time-budget=10000', `--user-data-dir=${profile}`];
    if (process.env.HARNESS_CHROMIUM_NO_SANDBOX === '1') args.push('--no-sandbox');
    const child = spawn(command, [...args, url], { stdio: ['ignore', 'pipe', 'pipe'] });
    let stdout = '';
    let stderr = '';
    child.stdout.setEncoding('utf8').on('data', chunk => { stdout += chunk; });
    child.stderr.setEncoding('utf8').on('data', chunk => { stderr += chunk; });
    const timer = setTimeout(() => child.kill('SIGKILL'), 30000);
    child.once('error', error => { clearTimeout(timer); reject(error); });
    child.once('close', status => { clearTimeout(timer); resolve({ status, stdout, stderr }); });
  });
}
