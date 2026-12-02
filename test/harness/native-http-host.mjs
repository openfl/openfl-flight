import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { createServer as http } from 'node:http';
import { createServer as https } from 'node:https';
import os from 'node:os';
import path from 'node:path';

const [command, ...args] = process.argv.slice(2);
if (!command) throw new Error('Supply the command for the compiled NativeURLLoaderLoopback probe');

let cancelled = false;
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
      response.on('close', () => { cancelled = true; });
      response.writeHead(200, { 'Content-Length': 131072 }).write(Buffer.alloc(65536));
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
  const child = spawn(command, [...args, base, storage], { stdio: 'inherit' });
  const timeout = setTimeout(() => child.kill('SIGKILL'), 12000);
  try {
    const [status] = await once(child, 'exit');
    assert.equal(status, 0);
    assert.equal(cancelled, true);
  } finally {
    clearTimeout(timeout);
  }
} finally {
  server.closeAllConnections();
  server.close();
  rmSync(storage, { recursive: true, force: true });
}
