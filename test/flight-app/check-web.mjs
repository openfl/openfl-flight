import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { readFile } from 'node:fs/promises';
import { createServer } from 'node:http';
import path from 'node:path';

const directory = process.argv[2];
if (!directory) throw new Error('Supply the compiled browser app directory');
const probeMode = process.argv[3] ?? '--flight-app';
const routes = new Map([
  ['/index.html', 'text/html'],
  ['/app.mjs', 'application/javascript'],
  ['/app.js', 'application/javascript'],
  ['/howler.min.js', 'application/javascript'],
  ['/assets/pitch.wav', 'audio/wav'],
  ['/assets/message.txt', 'text/plain'],
  ['/assets/NotoSerif-Regular.ttf', 'font/ttf'],
  ['/assets/preload.txt', 'text/plain'],
  ['/assets/lazy.txt', 'text/plain'],
  ['/assets/library.json', 'application/json'],
]);
const assetRequests = [];
const server = createServer(async (request, response) => {
  const contentType = routes.get(request.url);
  if (!contentType) {
    response.writeHead(404).end();
    return;
  }
  try {
    const body = await readFile(path.join(directory, request.url));
    if (probeMode === '--asset-startup' && request.url.startsWith('/assets/')) assetRequests.push(request.url);
    response.writeHead(200, { 'Content-Type': contentType, 'Content-Length': body.length }).end(body);
  } catch {
    response.writeHead(500).end();
  }
});
server.listen(0, '127.0.0.1');
try {
  await once(server, 'listening');
  const url = `http://127.0.0.1:${server.address().port}/index.html`;
  const probe = spawn(process.execPath,
    [path.resolve(import.meta.dirname, '../display-smoke/check-browser.mjs'), url, probeMode, ...process.argv.slice(4)],
    { stdio: 'inherit' });
  const [status] = await once(probe, 'exit');
  if (status !== 0) throw new Error('The Lime-free browser application smoke failed');
  if (probeMode === '--asset-startup') {
    assert.deepEqual(assetRequests, ['/assets/preload.txt', '/assets/lazy.txt', '/assets/library.json']);
  }
} finally {
  server.close();
}
