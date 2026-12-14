import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { mkdtemp, readFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { setTimeout as delay } from 'node:timers/promises';

const [url, timeout = '1500'] = process.argv.slice(2);
if (!url || !Number.isFinite(Number(timeout)) || Number(timeout) <= 0) {
  throw new Error('Supply the served Lime unit project URL and optional timeout in seconds');
}
const profile = await mkdtemp(path.join(tmpdir(), 'lime-unit-'));
const browser = spawn(process.env.CHROMIUM || 'chromium', [
  '--headless', '--no-first-run', '--disable-background-networking', '--disable-component-update',
  '--remote-debugging-port=0', `--user-data-dir=${profile}`,
  '--autoplay-policy=no-user-gesture-required', '--enable-unsafe-swiftshader',
  '--use-gl=angle', '--use-angle=swiftshader', 'about:blank',
], { stdio: ['ignore', 'ignore', 'inherit'] });
const exited = once(browser, 'exit');
let socket;
try {
  const portFile = path.join(profile, 'DevToolsActivePort');
  const port = await poll(async () => {
    try {
      return (await readFile(portFile, 'utf8')).split('\n')[0];
    } catch (error) {
      if (error.code !== 'ENOENT') throw error;
    }
  }, 30, 'Chromium debugging port');
  const page = await poll(async () => {
    const response = await fetch(`http://127.0.0.1:${port}/json/list`);
    return (await response.json()).find(target => target.url === 'about:blank' && target.type === 'page');
  }, 30, 'Chromium page');
  socket = new WebSocket(page.webSocketDebuggerUrl);
  await new Promise((resolve, reject) => {
    socket.addEventListener('open', resolve, { once: true });
    socket.addEventListener('error', reject, { once: true });
  });
  const pending = new Map();
  let id = 0;
  let complete = false;
  socket.addEventListener('message', event => {
    const message = JSON.parse(event.data);
    const callback = pending.get(message.id);
    if (callback) {
      pending.delete(message.id);
      if (message.error) callback.reject(new Error(message.error.message));
      else callback.resolve(message.result);
    }
    if (message.method === 'Runtime.consoleAPICalled') {
      const line = message.params.args.map(argument => argument.value ?? argument.description).join(' ');
      console.log(line);
      if (line.startsWith('LIME_UNIT ') && JSON.parse(line.slice('LIME_UNIT '.length)).complete === true) complete = true;
    } else if (message.method === 'Runtime.exceptionThrown') {
      const failure = message.params.exceptionDetails;
      console.error(failure.exception?.description ?? failure.text);
    }
  });
  socket.addEventListener('close', () => {
    for (const { reject } of pending.values()) reject(new Error('Chromium debugger closed'));
    pending.clear();
  });
  function send(method, params = {}) {
    return new Promise((resolve, reject) => {
      const request = ++id;
      pending.set(request, { resolve, reject });
      socket.send(JSON.stringify({ id: request, method, params }));
    });
  }
  await send('Runtime.enable');
  await send('Browser.grantPermissions', { origin: new URL(url).origin, permissions: ['geolocation'] });
  await send('Emulation.setGeolocationOverride', { latitude: 51.5007, longitude: -0.1246, accuracy: 5 });
  const navigation = await send('Page.navigate', { url });
  if (navigation.errorText) throw new Error(navigation.errorText);
  await poll(() => complete, Number(timeout), 'Lime unit result');
} finally {
  socket?.close();
  browser.kill();
  await exited;
  await rm(profile, { recursive: true, force: true });
}

async function poll(read, seconds, description) {
  const end = Date.now() + seconds * 1000;
  while (Date.now() < end) {
    if (browser.exitCode != null || browser.signalCode != null) throw new Error('Chromium exited before reporting results');
    const result = await read();
    if (result) return result;
    await delay(100);
  }
  throw new Error(`Timed out waiting for ${description}`);
}
