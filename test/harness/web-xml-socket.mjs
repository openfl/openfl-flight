import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { once } from 'node:events';
import { createServer } from 'node:http';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const [bundle] = process.argv.slice(2);
if (!bundle) throw new Error('Supply the bundle for WebXMLSocketProbe');

function frame(opcode, body) {
  const payload = Buffer.from(body);
  assert(payload.length < 126);
  return Buffer.concat([Buffer.of(0x80 | opcode, payload.length), payload]);
}

const connections = new Set();
const server = createServer();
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
  globalThis.window = globalThis;
  globalThis.location = new URL('http://127.0.0.1:' + server.address().port + '/');
  globalThis.document = { location, createElement: () => ({ getContext: () => ({ fillRect() {} }) }) };
  let finish;
  const complete = new Promise(resolveResult => { finish = resolveResult; });
  globalThis.xmlSocketResult = finish;
  const timeout = setTimeout(() => { throw new Error('The XMLSocket loopback did not finish'); }, 5000);
  try {
    await import(pathToFileURL(resolve(bundle)).href);
    assert.deepEqual(await complete, {
      received: ['<one/>', '<two/>', '<three', '/>'],
      errors: ['ioError:false', 'close'],
    });
  } finally {
    clearTimeout(timeout);
  }
} finally {
  for (const connection of connections) connection.destroy();
  server.close();
}
