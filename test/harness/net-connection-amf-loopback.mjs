import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { createServer } from 'node:http';
import os from 'node:os';
import path from 'node:path';

const [mode, command, ...args] = process.argv.slice(2);
if (!command || !['native', 'browser'].includes(mode) || (mode === 'browser' && args.length !== 1)) {
  throw new Error('Use native <probe command> [arguments] or browser <Chromium> <app.mjs>');
}
const bundle = mode === 'browser' ? readFileSync(args[0]) : null;
const profile = bundle ? mkdtempSync(path.join(os.tmpdir(), 'openfl-amf-browser-')) : null;
const u16 = n => Buffer.from([n >> 8, n & 255]);
const u32 = n => Buffer.from([n >> 24 & 255, n >> 16 & 255, n >> 8 & 255, n & 255]);
function utf(value) {
  const bytes = Buffer.from(value, 'utf8');
  return Buffer.concat([u16(bytes.length), bytes]);
}

// Encoded arrays contain 7, a two-byte UTF-8 string, true and null.
const requests = [
  Buffer.concat([Buffer.from('0a0000000400401c00000000000002', 'hex'), utf('é'), Buffer.from([1, 1, 5])]),
  Buffer.from('1109090104070605c3a90301', 'hex'),
];
const responses = [
  Buffer.concat([Buffer.from([2]), utf('reply')]),
  Buffer.concat([Buffer.from([0x11, 6, 7]), Buffer.from('bad')]),
];
const seen = [];
let failure;
const server = createServer(async (request, response) => {
  try {
    if (bundle && request.url === '/') {
      response.writeHead(200, { 'Content-Type': 'text/html' })
        .end('<!doctype html><body><script type="module" src="/app.mjs"></script></body>');
      return;
    }
    if (bundle && request.url === '/app.mjs') {
      response.writeHead(200, { 'Content-Type': 'text/javascript' }).end(bundle);
      return;
    }
    if (request.url !== '/amf') {
      response.writeHead(404).end();
      return;
    }
    assert.equal(request.method, 'POST');
    assert.equal(request.headers['content-type'], 'application/x-amf');
    const contents = [];
    for await (const chunk of request) contents.push(chunk);
    const index = seen.length;
    const version = index === 0 ? 0 : 3;
    const operation = index === 0 ? 'Example.amf0' : 'Example.amf3';
    const responseURI = '/' + (index + 1);
    assert.deepEqual(Buffer.concat(contents), Buffer.concat([
      u16(version), u16(0), u16(1), utf(operation), utf(responseURI), u32(requests[index].length), requests[index],
    ]));
    seen.push(operation);
    const target = responseURI + (index === 0 ? '/onResult' : '/onStatus');
    const body = responses[index];
    response.writeHead(200, { 'Content-Type': 'application/x-amf' }).end(Buffer.concat([
      u16(version), u16(0), u16(1), utf(target), utf('null'), u32(body.length), body,
    ]));
  } catch (error) {
    failure = error;
    response.writeHead(500).end(String(error));
  }
});
server.listen(0, '127.0.0.1');
await once(server, 'listening');
const origin = 'http://127.0.0.1:' + server.address().port;

try {
  const options = bundle
    ? ['--headless', '--dump-dom', '--virtual-time-budget=10000', '--user-data-dir=' + profile, origin]
    : [...args, origin];
  if (bundle && process.env.HARNESS_CHROMIUM_NO_SANDBOX === '1') options.unshift('--no-sandbox');
  const child = spawn(command, options, { stdio: ['ignore', 'pipe', 'inherit'] });
  let out = '';
  child.stdout.setEncoding('utf8').on('data', chunk => { out += chunk; });
  const timer = setTimeout(() => child.kill('SIGKILL'), 25000);
  try {
    const [status] = await once(child, 'close');
    if (failure) throw failure;
    assert.equal(status, 0);
    assert.deepEqual(seen, ['Example.amf0', 'Example.amf3']);
    assert.match(out, bundle ? /data-amf="pass"/ : /PASS NetConnection HTTP AMF0 result and AMF3 status/);
  } finally {
    clearTimeout(timer);
  }
  console.log('PASS AMF0 and AMF3 request envelopes and callbacks');
} finally {
  server.closeAllConnections();
  server.close();
  if (profile) rmSync(profile, { recursive: true, force: true });
}
