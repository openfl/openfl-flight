// lime-flight's shared caches keep what another checkout may be using: pruning removes only entries unused for two
// weeks, never the current one or one still being built, and a use stamps the entry (review ruling, 2026-12-26). A
// runtime pruned while another gate ran it failed every later HashLink run of that gate.
import { existsSync, mkdirSync, mkdtempSync, rmSync, utimesSync, writeFileSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { markCacheUsed, pruneUnusedCache } from '../../lime/tools/flight/flight-toolchain.mjs';

const cache = mkdtempSync(path.join(os.tmpdir(), 'lime-flight-cache-'));
const day = 24 * 60 * 60 * 1000;
const age = (target, days) => utimesSync(target, new Date(Date.now() - days * day), new Date(Date.now() - days * day));
function entry(name, { days = 0, stamped = null } = {}) {
  const directory = path.join(cache, name);
  mkdirSync(directory);
  writeFileSync(path.join(directory, 'hl'), '');
  age(directory, days);
  if (stamped != null) {
    markCacheUsed(directory);
    age(`${directory}.used`, stamped);
  }
  return directory;
}
try {
  const current = entry('hashlink-current', { days: 40 });
  const recent = entry('hashlink-recent', { days: 40, stamped: 3 });
  const stale = entry('hashlink-stale', { days: 40, stamped: 20 });
  const unstampedOld = entry('hashlink-unstamped-old', { days: 30 });
  const unstampedNew = entry('hashlink-unstamped-new', { days: 2 });
  const building = entry(`hashlink-next.building-${process.pid}`, { days: 30 });
  const other = entry('cmake-3.31.6', { days: 90 });
  mkdirSync(`${stale}.symbols`);
  pruneUnusedCache(cache, name => name.startsWith('hashlink-'), current);
  const expect = (directory, kept) => {
    if (existsSync(directory) !== kept) throw new Error(`${path.basename(directory)} should be ${kept ? 'kept' : 'removed'}`);
  };
  expect(current, true);
  expect(recent, true);
  expect(unstampedNew, true);
  expect(building, true);
  expect(other, true);
  expect(stale, false);
  expect(`${stale}.symbols`, false);
  expect(`${stale}.used`, false);
  expect(unstampedOld, false);
  // A use refreshes the stamp, so a runtime in use is never two weeks old
  markCacheUsed(recent);
  console.log('PASS shared cache pruning keeps current, recently used and in-progress entries, removes only those unused for 14 days');
} finally {
  rmSync(cache, { recursive: true, force: true });
}
