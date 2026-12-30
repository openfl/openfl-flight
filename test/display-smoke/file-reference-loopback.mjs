import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { createServer } from 'node:http';
import os from 'node:os';
import path from 'node:path';
import { browserGLArgs } from '../harness/browser-gl.mjs';

const [mode, command, ...args] = process.argv.slice(2);
if (!['browser', 'native'].includes(mode) || !command || (mode === 'browser' && args.length !== 1)) {
  throw new Error('Use browser <Chromium> <app.mjs> or native <probe command> [arguments]');
}
const bundle = mode === 'browser' ? readFileSync(args[0]) : null;
const directory = mkdtempSync(path.join(os.tmpdir(), 'openfl-file-transfer-'));
const source = 'fixture bytes é';
const download = 'round-trip ✓';
let uploaded = false;
let downloaded = false;
const server = createServer(async (request, response) => {
  try {
    switch (request.url) {
      case '/':
        response.writeHead(200, { 'Content-Type': 'text/html' }).end('<!doctype html><body><script type="module" src="/app.mjs"></script>');
        break;
      case '/app.mjs':
        response.writeHead(200, { 'Content-Type': 'text/javascript' }).end(bundle);
        break;
      case '/download':
        downloaded = true;
        response.writeHead(200, { 'Content-Type': 'application/octet-stream', 'Content-Length': Buffer.byteLength(download) }).end(download);
        break;
      case '/upload': {
        assert.equal(request.method, 'POST');
        const match = /^multipart\/form-data; boundary=(.+)$/.exec(request.headers['content-type']);
        assert.ok(match);
        const chunks = [];
        for await (const chunk of request) chunks.push(chunk);
        const body = Buffer.concat(chunks);
        assert.ok(body.includes(Buffer.from(`--${match[1]}\r\n`)));
        assert.ok(body.toString('latin1').endsWith(`--${match[1]}--\r\n`));
        assert.ok(body.includes(Buffer.from('name="payload"; filename="source.bin"')));
        assert.ok(body.includes(Buffer.from('name="tag"\r\n\r\nwith space')));
        assert.ok(body.includes(Buffer.from(source)));
        uploaded = true;
        response.writeHead(200, { 'Content-Type': 'text/plain', 'Content-Length': 15 }).end('upload accepted');
        break;
      }
      default: response.writeHead(404).end();
    }
  } catch (error) {
    response.writeHead(500).end(String(error));
  }
});

server.listen(0, '127.0.0.1');
await once(server, 'listening');
const url = 'http://127.0.0.1:' + server.address().port;
try {
  let child;
  if (mode === 'browser') {
    const options = ['--headless', ...browserGLArgs, '--no-first-run', '--disable-dev-shm-usage', '--dump-dom', '--virtual-time-budget=10000',
      `--user-data-dir=${path.join(directory, 'chromium')}`, url];
    if (process.env.HARNESS_CHROMIUM_NO_SANDBOX === '1') options.unshift('--no-sandbox');
    child = spawn(command, options, { stdio: ['ignore', 'pipe', 'inherit'] });
  } else {
    // SDL's real Linux picker invokes Zenity. Supply deterministic choices in this child environment.
    writeFileSync(path.join(directory, 'source.bin'), source);
    writeFileSync(path.join(directory, 'second.txt'), 'second');
    writeFileSync(path.join(directory, 'zenity'), `#!/bin/sh
if [ "$1" = "--version" ]; then
  echo 3.44.0
  exit 0
fi
{
  printf '%s\\0' "$@"
  printf '\\0'
} >> "$OPENFL_FILE_FIXTURE/dialog-args.txt"
for argument in "$@"; do
  case "$argument" in
    --directory) printf '%s\\n' "$OPENFL_FILE_FIXTURE"; exit 0 ;;
    --save) printf '%s\\n' "$OPENFL_FILE_FIXTURE/response.txt"; exit 0 ;;
    --multiple) printf '%s\\n' "$OPENFL_FILE_FIXTURE/source.bin" "$OPENFL_FILE_FIXTURE/second.txt"; exit 0 ;;
  esac
done
printf '%s\\n' "$OPENFL_FILE_FIXTURE/source.bin"
`, { mode: 0o755 });
    child = spawn(command, [...args, url, directory], {
      env: { ...process.env, SDL_FILE_DIALOG_DRIVER: 'zenity', OPENFL_FILE_FIXTURE: directory, PATH: directory + ':' + process.env.PATH },
      stdio: 'inherit',
    });
  }
  let out = '';
  child.stdout?.setEncoding('utf8').on('data', chunk => { out += chunk; });
  const timer = setTimeout(() => child.kill('SIGKILL'), 25000);
  try {
    const [status] = await once(child, 'close');
    assert.equal(status, 0);
  } finally {
    clearTimeout(timer);
  }
  if (mode === 'browser') assert.match(out, /data-file-transfer="pass"/);
  else {
    const dialogs = readFileSync(path.join(directory, 'dialog-args.txt'), 'utf8')
      .split('\0\0').map(dialog => dialog.split('\0'));
    const checkDialog = (title, location) => {
      const args = dialogs.find(dialog => dialog.includes('--title') && dialog[dialog.indexOf('--title') + 1] === title);
      assert.ok(args, `Missing dialog title ${title}`);
      assert.equal(path.resolve(args[args.indexOf('--filename') + 1]), path.resolve(location));
      return args;
    };
    checkDialog('Choose a folder', path.join(directory, 'source.bin'));
    checkDialog('Save document', path.join(directory, 'suggested.txt'));
    const open = checkDialog('Choose documents', directory + path.sep);
    assert.ok(open.includes('--file-filter=Document files | *.[tT][xX][tT] *.[bB][iI][nN]'));
  }
  assert.ok(uploaded && downloaded);
} finally {
  server.closeAllConnections();
  server.close();
  rmSync(directory, { recursive: true, force: true });
}
