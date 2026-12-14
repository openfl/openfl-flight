import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { mkdtemp, readFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { setTimeout as delay } from 'node:timers/promises';

const [executable, url, seconds] = process.argv.slice(2);
const profile = await mkdtemp(join(tmpdir(), 'openfl-suite-chromium-'));
// Chromium puts its singleton socket under TMPDIR and uses a 108-byte Unix socket path.
const env = Buffer.byteLength(tmpdir()) > 60 ? { ...process.env, TMPDIR: '/tmp' } : process.env;
const chromium = spawn(executable, [
  '--headless', '--no-first-run', '--disable-background-networking', '--disable-component-update',
  '--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE localhost, EXCLUDE 127.0.0.1',
  '--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--remote-debugging-port=0',
  `--user-data-dir=${profile}`, url,
], { env, stdio: ['ignore', 'ignore', 'inherit'] });
let launchError;
const exited = once(chromium, 'exit').catch(error => { launchError = error; });
const deadline = Date.now() + Number(seconds) * 1000;
let socket;

try {
  const port = await until(async () => {
    const file = await readFile(join(profile, 'DevToolsActivePort'), 'utf8').catch(() => '');
    return file.split('\n')[0];
  }, 'Chromium debugging port');
  const page = await until(async () => {
    const pages = await fetch(`http://127.0.0.1:${port}/json/list`).then(response => response.json());
    return pages.find(candidate => candidate.url === url);
  }, 'suite page');
  socket = new WebSocket(page.webSocketDebuggerUrl);
  await once(socket, 'open');
  let sequence = 0;
  socket.addEventListener('message', ({ data }) => {
    const event = JSON.parse(data);
    if (event.method === 'Runtime.exceptionThrown') {
      const details = event.params.exceptionDetails;
      console.error(details.exception?.description ?? details.text);
    }
  });
  function request(method, params) {
    return new Promise((resolve, reject) => {
      const id = ++sequence;
      const listener = ({ data }) => {
        const response = JSON.parse(data);
        if (response.id !== id) return;
        socket.removeEventListener('message', listener);
        if (response.error) reject(new Error(response.error.message));
        else resolve(response.result);
      };
      socket.addEventListener('message', listener);
      socket.send(JSON.stringify({ id, method, params }));
    });
  }
  await request('Runtime.enable');
  const result = await until(async () => {
    const response = await request('Runtime.evaluate', {
      expression: 'document.body?.dataset.openflSuite', returnByValue: true,
    });
    return response.result.value;
  }, 'utest case report');
  console.log(`OPENFL_SUITE_RESULT ${result}`);
} finally {
  socket?.close();
  chromium.kill();
  await exited;
  await rm(profile, { recursive: true, force: true, maxRetries: 5 });
}

async function until(read, label) {
  while (Date.now() < deadline) {
    if (launchError) throw launchError;
    if (chromium.exitCode !== null || chromium.signalCode !== null) throw new Error(`Chromium exited before ${label}`);
    const value = await read();
    if (value) return value;
    await delay(100);
  }
  throw new Error(`Timed out waiting for ${label}`);
}
