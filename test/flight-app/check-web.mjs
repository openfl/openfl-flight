import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { readFile } from 'node:fs/promises';
import { createServer } from 'node:http';
import path from 'node:path';

const directory = process.argv[2];
if (!directory) throw new Error('Supply the compiled browser app directory');
const probeMode = process.argv[3] ?? '--flight-app';
// `--query=canvas` selects the probe's render context through the page query, as `?canvas` does.
const queryArgument = process.argv.slice(4).find(argument => argument.startsWith('--query='));
const extraArguments = process.argv.slice(4).filter(argument => argument !== queryArgument);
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
  ['/assets/reload-icon.png', 'image/png'],
]);
const assetRequests = [];
const server = createServer(async (request, response) => {
  const requestPath = request.url.split('?')[0];
  const contentType = routes.get(requestPath);
  if (!contentType) {
    response.writeHead(404).end();
    return;
  }
  try {
    const body = await readFile(path.join(directory, requestPath));
    if (probeMode === '--asset-startup' && requestPath.startsWith('/assets/')) assetRequests.push(requestPath);
    response.writeHead(200, { 'Content-Type': contentType, 'Content-Length': body.length }).end(body);
  } catch {
    response.writeHead(500).end();
  }
});
server.listen(0, '127.0.0.1');
try {
  await once(server, 'listening');
  const url = `http://127.0.0.1:${server.address().port}/index.html${queryArgument ? `?${queryArgument.slice(8)}` : ''}`;
  const probe = spawn(process.execPath,
    [path.resolve(import.meta.dirname, '../display-smoke/check-browser.mjs'), url, probeMode, ...extraArguments],
    { stdio: 'inherit' });
  const [status] = await once(probe, 'exit');
  if (status !== 0) throw new Error('The Lime-free browser application smoke failed');
  if (probeMode === '--asset-startup') {
    // As stock Lime 8.4.0, each of the probe's two concurrent loadBytes calls fetches the file (Bytes.loadFromFile);
    // the image is fetched by the bitmap reload check
    assert.deepEqual(assetRequests,
      ['/assets/preload.txt', '/assets/lazy.txt', '/assets/lazy.txt', '/assets/library.json', '/assets/reload-icon.png']);
  }
} finally {
  server.close();
}
