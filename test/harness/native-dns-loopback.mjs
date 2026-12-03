import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { createServer } from 'node:net';

const [command, ...args] = process.argv.slice(2);
if (!command) throw new Error('Supply the command for DnsResolverProbe');

function words(...values) {
  const bytes = Buffer.alloc(values.length * 2);
  values.forEach((value, index) => bytes.writeUInt16BE(value, index * 2));
  return bytes;
}

function name(value) {
  const labels = value.split('.').flatMap(label => [Buffer.from([label.length]), Buffer.from(label)]);
  return Buffer.concat([...labels, Buffer.from([0])]);
}

const ipv6 = Buffer.from('20010db8000000000000000000000042', 'hex');
const reverseIpv6 = ipv6.toString('hex').split('').reverse().join('.');
const responses = new Map([
  ['v4.records.test', [1, Buffer.from([192, 0, 2, 42])]],
  ['v6.records.test', [28, ipv6]],
  ['records.test', [15, Buffer.concat([words(10), name('mail.records.test')])]],
  ['42.2.0.192.in-addr.arpa', [12, name('v4.records.test')]],
  [reverseIpv6 + '.ip6.arpa', [12, name('v6.records.test')]],
  ['_sip._tcp.records.test', [33, Buffer.concat([words(5, 2, 5060), name('sip.records.test')])]],
]);
const queried = new Set();
const server = createServer(socket => {
  socket.on('error', error => {
    if (error.code !== 'ECONNRESET') throw error;
  });
  let pending = Buffer.alloc(0);
  socket.on('data', chunk => {
    pending = Buffer.concat([pending, chunk]);
    if (pending.length < 2 || pending.length < pending.readUInt16BE() + 2) return;
    const query = pending.subarray(2);
    let offset = 12;
    const labels = [];
    while (query[offset] > 0) {
      const size = query[offset++];
      labels.push(query.toString('ascii', offset, offset + size));
      offset += size;
    }
    const domain = labels.join('.');
    queried.add(domain);
    const type = query.readUInt16BE(offset + 1);
    const id = query.readUInt16BE();
    const question = query.subarray(12);
    if (domain === 'missing.records.test') {
      const response = Buffer.concat([words(id, 0x8183, 1, 0, 0, 0), question]);
      socket.end(Buffer.concat([words(response.length), response]));
      return;
    }
    const [expectedType, data] = responses.get(domain) ?? [];
    assert.equal(type, expectedType, 'Unexpected DNS question for ' + domain);
    const answer = Buffer.concat([words(0xc00c, type, 1, 0, 180, data.length), data]);
    const response = Buffer.concat([words(id, 0x8180, 1, 1, 0, 0), question, answer]);
    socket.end(Buffer.concat([words(response.length), response]));
  });
});

server.listen(0, '127.0.0.1');
await once(server, 'listening');
const probe = spawn(command, [...args, String(server.address().port)], { stdio: 'inherit' });
const timer = setTimeout(() => probe.kill(), 10000);
try {
  const [code, signal] = await once(probe, 'exit');
  assert.equal(code, 0, 'DnsResolverProbe exited with ' + (signal ?? code));
  assert.equal(queried.size, responses.size + 1);
} finally {
  clearTimeout(timer);
  server.close();
}
