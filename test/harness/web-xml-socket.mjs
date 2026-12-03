import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { createHash } from 'node:crypto';
import { once } from 'node:events';
import { mkdtempSync, readFileSync, rmSync } from 'node:fs';
import os from 'node:os';
import { createServer } from 'node:http';
import { join, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const parameters = process.argv.slice(2);
const [browser, bundle] = parameters[0] === '--browser' ? parameters.slice(1) : [null, ...parameters];
if (!bundle) throw new Error('Supply [--browser <Chromium>] <bundle> for WebXMLSocketProbe');
const expected = {
  received: ['<one/>', '<two/>', '<three', '/>'],
  errors: ['ioError:false', 'close'],
};

function frame(opcode, body) {
  const payload = Buffer.from(body);
  assert(payload.length < 126);
  return Buffer.concat([Buffer.of(0x80 | opcode, payload.length), payload]);
}

const connections = new Set();
const script = browser ? readFileSync(bundle) : null;
let reportBrowser;
const browserResult = new Promise(resolveResult => { reportBrowser = resolveResult; });
const server = createServer((request, response) => {
  if (browser && request.url === '/') {
    response.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' }).end(`<!doctype html><body>
<script>
const report = value => fetch('/result', { method: 'POST', body: JSON.stringify(value) });
globalThis.xmlSocketResult = value => report({ value });
window.addEventListener('error', event => report({ error: event.message }));
</script>
<script type="module" src="/app.mjs"></script>`);
  } else if (browser && request.url === '/app.mjs') {
    response.writeHead(200, { 'Content-Type': 'text/javascript; charset=utf-8' }).end(script);
  } else if (browser && request.method === 'POST' && request.url === '/result') {
    let body = '';
    request.setEncoding('utf8').on('data', chunk => { body += chunk; });
    request.once('end', () => {
      response.writeHead(204).end();
      reportBrowser(JSON.parse(body));
    });
  } else {
    response.writeHead(404).end();
  }
});
server.on('upgrade', (request, socket, head) => {
  connections.add(socket);
  socket.once('close', () => connections.delete(socket));
  if (request.url === '/failure') {
    socket.end('HTTP/1.1 403 Forbidden\r\nContent-Length: 0\r\nConnection: close\r\n\r\n');
    return;
  }

  assert.equal(request.url, '/xml');
  assert.equal(head.length, 0);
  const accept = createHash('sha1')
    .update(request.headers['sec-websocket-key'] + '258EAFA5-E914-47DA-95CA-C5AB0DC85B11')
    .digest('base64');
  socket.write([
    'HTTP/1.1 101 Switching Protocols',
    'Upgrade: websocket',
    'Connection: Upgrade',
    'Sec-WebSocket-Accept: ' + accept,
    '',
    '',
  ].join('\r\n'));

  let pending = Buffer.alloc(0);
  socket.on('data', chunk => {
    pending = Buffer.concat([pending, chunk]);
    while (pending.length >= 6) {
      const opcode = pending[0] & 0x0f;
      const length = pending[1] & 0x7f;
      assert(pending[1] & 0x80);
      assert(length < 126);
      if (pending.length < 6 + length) break;
      const payload = Buffer.from(pending.subarray(6, 6 + length));
      for (let index = 0; index < payload.length; index++) payload[index] ^= pending[2 + (index % 4)];
      pending = pending.subarray(6 + length);
      if (opcode === 8) {
        socket.end();
        return;
      }
      assert.equal(opcode, 2);
      assert.equal(payload.toString(), '<out>✓</out>\0');
      socket.write(Buffer.concat([
        frame(1, '<one/>'),
        frame(2, '<two/>\0<also/>\0'),
        frame(1, '<three'),
        frame(1, '/>'),
        frame(8, Buffer.of(3, 232)),
      ]));
    }
  });
});

server.listen(0, '127.0.0.1');
await once(server, 'listening');
try {
  if (browser) await checkBrowser();
  else await checkNode();
  console.log('PASS XMLSocket message boundaries, error, and close');
} finally {
  for (const connection of connections) connection.destroy();
  server.close();
}

async function checkBrowser() {
  const profile = mkdtempSync(join(os.tmpdir(), 'openfl-xml-socket-'));
  const url = `http://127.0.0.1:${server.address().port}/`;
  const args = ['--headless', '--no-first-run', '--disable-background-networking', `--user-data-dir=${profile}`];
  if (process.env.HARNESS_CHROMIUM_NO_SANDBOX === '1') args.push('--no-sandbox');
  const child = spawn(browser, [...args, url], { stdio: ['ignore', 'ignore', 'pipe'] });
  const closed = once(child, 'close');
  let stderr = '';
  child.stderr.setEncoding('utf8').on('data', chunk => { stderr += chunk; });
  let timeout;
  const deadline = new Promise((_, reject) => {
    timeout = setTimeout(() => reject(new Error('Browser did not complete the XMLSocket loopback')), 15000);
  });
  try {
    const result = await Promise.race([
      browserResult,
      closed.then(([status]) => { throw new Error(`Chromium exited with ${status}\n${stderr}`); }),
      deadline,
    ]);
    assert.equal(result.error, undefined);
    assert.deepEqual(result.value, expected);
  } finally {
    clearTimeout(timeout);
    child.kill();
    await closed.catch(() => {});
    rmSync(profile, { recursive: true, force: true });
  }
}

async function checkNode() {
  globalThis.window = globalThis;
  globalThis.location = new URL('http://127.0.0.1:' + server.address().port + '/');
  globalThis.document = { location, createElement: () => ({ getContext: () => ({ fillRect() {} }) }) };
  let finish;
  const complete = new Promise(resolveResult => { finish = resolveResult; });
  globalThis.xmlSocketResult = finish;
  let timeout;
  const deadline = new Promise((_, reject) => {
    timeout = setTimeout(() => reject(new Error('The XMLSocket loopback did not finish')), 5000);
  });
  try {
    const execution = import(pathToFileURL(resolve(bundle)).href).then(() => complete);
    assert.deepEqual(await Promise.race([execution, deadline]), expected);
  } finally {
    clearTimeout(timeout);
  }
}
