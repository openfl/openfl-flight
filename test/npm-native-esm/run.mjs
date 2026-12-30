// Loads a built npm package's lib-esm in Chromium with no bundler (native ES modules, relative imports only) and
// reports how many module requests the typical app's imports make and how long they take to the first frame.
// Information, not a gate: it fails only if the page does not load.
// node test/npm-native-esm/run.mjs <built npm package> [runs]
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { readFile } from 'node:fs/promises';
import { createServer } from 'node:http';
import path from 'node:path';

const [packageRoot, runsArgument = '3'] = process.argv.slice(2);
if (!packageRoot) throw new Error('Usage: run.mjs <built npm package> [runs]');
const root = path.resolve(packageRoot);
const types = { '.js': 'text/javascript', '.html': 'text/html', '.json': 'application/json' };
const server = createServer(async (request, response) => {
  const requestPath = decodeURIComponent(request.url.split('?')[0]);
  let file;
  if (requestPath === '/index.html') file = path.join(import.meta.dirname, 'index.html');
  else if (requestPath.startsWith('/package/')) file = path.join(root, requestPath.slice('/package/'.length));
  if (!file || (file !== path.join(import.meta.dirname, 'index.html') && !file.startsWith(`${root}${path.sep}`))) {
    response.writeHead(404).end();
    return;
  }
  try {
    const body = await readFile(file);
    response.writeHead(200, { 'Content-Type': types[path.extname(file)] ?? 'application/octet-stream', 'Cache-Control': 'no-store' }).end(body);
  } catch {
    response.writeHead(404).end();
  }
});
server.listen(0, '127.0.0.1');
await once(server, 'listening');
let status = 0;
try {
  const url = `http://127.0.0.1:${server.address().port}/index.html`;
  for (let run = 1; run <= Number(runsArgument); run++) {
    // A new browser profile each run: every module is fetched, as on a first visit
    const probe = spawn(process.execPath, [path.resolve(import.meta.dirname, '../display-smoke/check-browser.mjs'), url, '--npm-native-esm'], { stdio: 'inherit' });
    const [code] = await once(probe, 'exit');
    if (code !== 0) {
      status = code ?? 1;
      break;
    }
  }
} finally {
  server.close();
}
process.exit(status);
