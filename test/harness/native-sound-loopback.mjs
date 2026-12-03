import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { mkdtemp, rm, writeFile } from 'node:fs/promises';
import { createServer } from 'node:http';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const [command, ...args] = process.argv.slice(2);
if (!command) throw new Error('Supply the command for NativeSoundLoadingProbe');

const samples = 800;
const wav = Buffer.alloc(44 + samples * 2);
wav.write('RIFF', 0);
wav.writeUInt32LE(wav.length - 8, 4);
wav.write('WAVEfmt ', 8);
wav.writeUInt32LE(16, 16);
wav.writeUInt16LE(1, 20);
wav.writeUInt16LE(1, 22);
wav.writeUInt32LE(8000, 24);
wav.writeUInt32LE(16000, 28);
wav.writeUInt16LE(2, 32);
wav.writeUInt16LE(16, 34);
wav.write('data', 36);
wav.writeUInt32LE(samples * 2, 40);
for (let index = 0; index < samples; index++) {
  wav.writeInt16LE(index % 2 === 0 ? 12000 : -12000, 44 + index * 2);
}

const work = await mkdtemp(join(tmpdir(), 'openfl-audio-'));
const requests = [];
let aborted = false;
const server = createServer((request, response) => {
  requests.push(request.url);
  const headers = { 'Content-Type': 'audio/wav', 'Content-Length': wav.length };
  if (request.url === '/stalled') {
    response.on('close', () => { aborted = !response.writableEnded; });
    const chunk = Buffer.alloc(65536);
    wav.copy(chunk);
    response.writeHead(200, { ...headers, 'Content-Length': chunk.length * 2 }).write(chunk);
  } else if (request.url === '/tone.wav') {
    response.writeHead(200, headers).end(wav);
  } else {
    response.writeHead(404).end();
  }
});

let timer;
let probe;
try {
  const file = join(work, 'tone.wav');
  await writeFile(file, wav);
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  const url = 'http://127.0.0.1:' + server.address().port;
  probe = spawn(command, [...args, file, url], { stdio: 'inherit' });
  timer = setTimeout(() => probe.kill(), 20000);
  const [code, signal] = await once(probe, 'exit');
  assert.equal(code, 0, 'NativeSoundLoadingProbe exited with ' + (signal ?? code));
  assert.deepEqual(requests, ['/stalled', '/tone.wav']);
  assert(aborted, 'Sound.close did not abort the unfinished HTTP response');
} finally {
  clearTimeout(timer);
  server.closeAllConnections();
  server.close();
  await rm(work, { recursive: true, force: true });
}
