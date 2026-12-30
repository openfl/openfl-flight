import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { createServer as http } from 'node:http';
import { createServer as https } from 'node:https';
import os from 'node:os';
import path from 'node:path';
import { browserGLArgs } from './browser-gl.mjs';

const parameters = process.argv.slice(2);
const browser = parameters[0] === '--browser';
const [command, ...args] = browser ? parameters.slice(1) : parameters;
if (!command || (browser && args.length !== 1)) {
  throw new Error('Supply a native probe command or --browser <Chromium> <app.mjs>');
}
const bundle = browser ? readFileSync(args[0]) : null;

const cancelled = new Set();
const sessionCookie = process.env.OPENFL_TEST_CERTIFICATE
  ? 'session=active; transport=tls'
  : 'session=active';
const server = process.env.OPENFL_TEST_CERTIFICATE
  ? https({
    cert: readFileSync(process.env.OPENFL_TEST_CERTIFICATE),
    key: readFileSync(process.env.OPENFL_TEST_PRIVATE_KEY),
  })
  : http();
server.on('request', async (request, response) => {
  const url = new URL(request.url, 'http://localhost');
  switch (url.pathname) {
    case '/':
      if (browser) {
        response.writeHead(200, { 'Content-Type': 'text/html' }).end('<!doctype html><body><script type="module" src="/app.mjs"></script>');
      } else response.writeHead(404).end();
      break;
    case '/app.mjs':
      if (browser) response.writeHead(200, { 'Content-Type': 'text/javascript' }).end(bundle);
      else response.writeHead(404).end();
      break;
    case '/cookie/login':
      response.writeHead(303, {
        Location: '/cookie/verify',
        'Set-Cookie': [
          'session=active; Path=/cookie; Max-Age=3600; Expires=Wed, 01 Jan 1997 00:00:00 GMT',
          'transport=tls; Path=/cookie; Secure',
          'narrow=1; Path=/cookie/verify',
        ],
      }).end();
      break;
    case '/cookie/verify':
      assert.equal(request.headers.cookie, 'narrow=1; ' + sessionCookie);
      response.end('ok');
      break;
    case '/cookie/reuse':
      assert.equal(request.headers.cookie, sessionCookie);
      response.end('ok');
      break;
    case '/cookie/optout':
      assert.equal(request.headers.cookie, undefined);
      response.setHeader('Set-Cookie', 'unmanaged=yes; Path=/cookie');
      response.end('ok');
      break;
    case '/cookie/logout':
      assert.equal(request.headers.cookie, sessionCookie);
      response.setHeader('Set-Cookie', [
        'session=deleted; Path=/cookie; Max-Age=0',
        'transport=deleted; Path=/cookie; Max-Age=0; Secure',
      ]);
      response.end('ok');
      break;
    case '/cookie/empty':
      assert.equal(request.headers.cookie, undefined);
      response.end('ok');
      break;
    case '/redirect':
      response.writeHead(302, { Location: 'text' }).end();
      break;
    case '/text':
      response.writeHead(200, { 'X-OpenFL': 'text' }).end('flight ✓');
      break;
    case '/variables':
      assert.equal(url.searchParams.get('query'), 'with a space');
      response.end('mark=%E2%9C%93');
      break;
    case '/echo': {
      assert.equal(request.method, 'POST');
      assert.equal(request.headers['x-openfl'], 'stream');
      const chunks = [];
      for await (const chunk of request) chunks.push(chunk);
      const body = Buffer.concat(chunks);
      assert.deepEqual(body, Buffer.from([0xe1]));
      response.end(body);
      break;
    }
    case '/cancel':
    case '/stream-cancel':
      response.on('close', () => { cancelled.add(url.pathname); });
      response.writeHead(200, { 'Content-Length': 131072 }).write(Buffer.alloc(65536));
      break;
    case '/after-cancel':
      response.writeHead(200, { 'Content-Length': 6 }).end('reused');
      break;
    case '/truncated':
      request.socket.end('HTTP/1.1 200 OK\r\nContent-Type: text/plain');
      break;
    default:
      response.writeHead(404).end();
  }
});

const storage = mkdtempSync(path.join(os.tmpdir(), 'openfl-http-'));
server.listen(0, '127.0.0.1');
await once(server, 'listening');
try {
  const protocol = process.env.OPENFL_TEST_CERTIFICATE ? 'https' : 'http';
  const base = protocol + '://localhost:' + server.address().port;
  const browserArgs = ['--headless', ...browserGLArgs, '--no-first-run', '--disable-dev-shm-usage', '--dump-dom',
    '--virtual-time-budget=8000', `--user-data-dir=${path.join(storage, 'chromium')}`, base];
  if (process.env.HARNESS_CHROMIUM_NO_SANDBOX === '1') browserArgs.unshift('--no-sandbox');
  const child = browser
    ? spawn(command, browserArgs, { stdio: ['ignore', 'pipe', 'inherit'] })
    : spawn(command, [...args, base, storage], { stdio: 'inherit' });
  let output = '';
  child.stdout?.setEncoding('utf8').on('data', chunk => { output += chunk; });
  const timeout = setTimeout(() => child.kill('SIGKILL'), 12000);
  try {
    const [status] = await once(child, 'close');
    assert.equal(status, 0);
    if (browser) assert.match(output, /data-url-loader-cancel="pass"/);
    assert.deepEqual(cancelled, new Set(['/cancel', '/stream-cancel']));
  } finally {
    clearTimeout(timeout);
  }
} finally {
  server.closeAllConnections();
  server.close();
  rmSync(storage, { recursive: true, force: true });
}
