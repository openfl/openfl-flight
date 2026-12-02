import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { readFileSync, readdirSync, writeFileSync } from 'node:fs';
import path from 'node:path';

const [reference, candidate, report] = process.argv.slice(2).map(filename => path.resolve(filename));
if (!reference || !candidate || !report) throw new Error('Usage: node scripts/npm/audit-package.mjs <extracted reference> <extracted candidate> <report.json>');
const referenceFiles = inventory(reference);
const candidateFiles = inventory(candidate);
const referenceManifest = JSON.parse(readFileSync(path.join(reference, 'package.json')));
const candidateManifest = JSON.parse(readFileSync(path.join(candidate, 'package.json')));
const fields = {};
for (const name of [...new Set([...Object.keys(referenceManifest), ...Object.keys(candidateManifest)])].sort()) {
  const original = referenceManifest[name];
  const built = candidateManifest[name];
  fields[name] = JSON.stringify(original) === JSON.stringify(built) ? 'identical' : { reference: original ?? null, candidate: built ?? null };
}
const referenceSwc = swcInventory(reference);
const candidateSwc = swcInventory(candidate);
const files = compare(referenceFiles, candidateFiles);
const swc = compare(referenceSwc, candidateSwc);
writeFileSync(report, JSON.stringify({ fields, files, swc }, null, 2) + '\n');
for (const [label, entries] of Object.entries({ files, swc })) {
  const counts = {};
  for (const state of Object.values(entries)) counts[state] = (counts[state] ?? 0) + 1;
  console.log(label, counts);
}

function inventory(root) {
  const files = new Map();
  for (const entry of readdirSync(root, { recursive: true, withFileTypes: true })) {
    if (!entry.isFile()) continue;
    const filename = path.join(entry.parentPath, entry.name);
    files.set(path.relative(root, filename), createHash('sha256').update(readFileSync(filename)).digest('hex'));
  }
  return files;
}

function swcInventory(root) {
  const result = spawnSync('unzip', ['-v', path.join(root, 'dist/openfl.swc')], { encoding: 'utf8' });
  if (result.error) throw result.error;
  if (result.status !== 0) throw new Error(result.stderr);
  const entries = new Map();
  for (const row of result.stdout.split('\n')) {
    const match = row.match(/^\s*\d+\s+\S+\s+\d+\s+\S+\s+\S+\s+\S+\s+([\da-f]{8})\s+(.+)$/i);
    if (match) entries.set(match[2], match[1]);
  }
  if (entries.size === 0) throw new Error('No SWC entries available for comparison');
  return entries;
}

function compare(reference, candidate) {
  return Object.fromEntries([...new Set([...reference.keys(), ...candidate.keys()])].sort().map(filename => [
    filename,
    !reference.has(filename) ? 'candidate-only' : !candidate.has(filename) ? 'reference-only'
      : reference.get(filename) === candidate.get(filename) ? 'identical' : 'different',
  ]));
}
