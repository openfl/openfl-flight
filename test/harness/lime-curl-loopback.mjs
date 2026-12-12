import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { createServer } from 'node:http';

const [command, ...args] = process.argv.slice(2);
if (!command) throw new Error('Supply the command for LimeCurlProbe');

const payloads = new Map([
  ['/bytes', Buffer.from([0x41, 0, 0xff, 0x42])],
  ['/first', Buffer.from('first')],
  ['/second', Buffer.from('second')],
]);
const server = createServer(async (request, response) => {
  if (request.headers['x-lime-probe'] !== 'ok') {
    response.writeHead(400).end();
    return;
  }
  let payload = payloads.get(request.url);
  if (request.method === 'POST' && request.url === '/echo') {
    const chunks = [];
    for await (const chunk of request) chunks.push(chunk);
    payload = Buffer.concat(chunks);
  }
  if (payload == null) {
    response.writeHead(404).end();
    return;
  }
  response.writeHead(200, { 'Content-Length': payload.length, 'X-Lime-Probe': 'ok' });
  response.end(payload);
});
server.listen(0, '127.0.0.1');
await once(server, 'listening');
try {
  const child = spawn(command, [...args, `http://127.0.0.1:${server.address().port}`], {
    stdio: 'inherit',
    signal: AbortSignal.timeout(15_000),
  });
  const [code] = await once(child, 'exit');
  process.exitCode = code ?? 1;
} finally {
  const closed = new Promise(resolve => server.close(resolve));
  server.closeAllConnections();
  await closed;
}
