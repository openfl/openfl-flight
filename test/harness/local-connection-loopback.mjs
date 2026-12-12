import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { randomUUID } from 'node:crypto';

const [command, ...args] = process.argv.slice(2);
if (!command) throw new Error('Pass the LocalConnectionProbe executable and its arguments.');

const name = `openfl-test-${randomUUID()}`;
const children = new Set();

function start(mode) {
  const child = spawn(command, [...args, mode, name], { stdio: ['ignore', 'pipe', 'pipe'] });
  children.add(child);
  let output = '';
  let errors = '';
  let markReady;
  const ready = new Promise(resolve => { markReady = resolve; });
  child.stdout.setEncoding('utf8').on('data', value => {
    output += value;
    if (output.includes('READY\n')) markReady();
  });
  child.stderr.setEncoding('utf8').on('data', value => { errors += value; });
  const finished = new Promise((resolve, reject) => {
    child.once('error', reject);
    child.once('close', (code, signal) => {
      children.delete(child);
      if (code === 0) resolve(output.trim().split('\n'));
      else reject(new Error(`${mode} exited with ${signal ?? code}\n${errors}\n${output}`));
    });
  });
  return {
    ready: mode === 'receive' ? Promise.race([ready, finished.then(() => { throw new Error(`${mode} exited before ready`); })]) : undefined,
    finished,
    kill: () => child.kill('SIGKILL'),
  };
}

const timer = setTimeout(() => {
  for (const child of children) child.kill();
}, 12_000);
try {
  const receiver = start('receive');
  await receiver.ready;
  assert.deepEqual(await start('contend').finished, ['DUPLICATE']);
  assert.deepEqual(await start('send').finished, ['STATUS status', 'STATUS status', 'STATUS error']);
  assert.deepEqual(await receiver.finished, ['READY', 'DELIVERED 1', 'DELIVERED 2']);
  assert.deepEqual(await start('reopen').finished, ['REOPENED']);
  const terminated = start('receive');
  await terminated.ready;
  terminated.kill();
  await assert.rejects(terminated.finished, /receive exited with SIGKILL/);
  assert.deepEqual(await start('reopen').finished, ['REOPENED']);
  console.log('PASS LocalConnection ownership, ordered AMF arguments, status, and name recovery');
} finally {
  clearTimeout(timer);
  for (const child of children) child.kill();
}
