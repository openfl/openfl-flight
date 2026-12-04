import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { createServer } from 'node:http';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const [command, ...args] = process.argv.slice(2);
if (!command) throw new Error('Supply the native probe command or --web <app.mjs>');
const responseBytes = Buffer.from([0, 225, 255]);
const server = createServer(async (request, response) => {
  switch (request.url) {
    case '/echo': {
      assert.equal(request.method, 'POST');
      const chunks = [];
      for await (const chunk of request) chunks.push(chunk);
      response.writeHead(201, { 'X-Pair': 'flight' });
      response.end(Buffer.concat(chunks));
      break;
    }
    case '/redirect':
      response.writeHead(302, { Location: '/bytes' }).end();
      break;
    case '/bytes':
      response.end(responseBytes);
      break;
    default:
      response.writeHead(404).end();
  }
});
server.listen(0, '127.0.0.1');
await once(server, 'listening');
const origin = 'http://127.0.0.1:' + server.address().port;
let timer;
try {
  if (command === '--web') {
    globalThis.limeProbeOrigin = origin;
    await import(pathToFileURL(resolve(args[0])));
    for (let elapsed = 0; elapsed < 3000 && !globalThis.limeProbePass; elapsed += 20)
      await new Promise(resolve => setTimeout(resolve, 20));
    assert.equal(globalThis.limeProbePass, true, 'Lime web HTTPRequest did not complete');
    console.log('PASS Lime HTTPRequest through Flight Web');
  } else {
    const child = spawn(command, [...args, origin], { stdio: ['inherit', 'pipe', 'inherit'] });
    let output = '';
    child.stdout.setEncoding('utf8');
    child.stdout.on('data', data => {
      output += data;
      process.stdout.write(data);
    });
    timer = setTimeout(() => child.kill(), 10000);
    const [code, signal] = await once(child, 'close');
    assert.equal(code, 0, 'Lime HTTPRequest probe exited with ' + (signal ?? code));
    assert.match(output, /^PASS Lime HTTPRequest$/m);
  }
} finally {
  clearTimeout(timer);
  server.closeAllConnections();
  server.close();
}
