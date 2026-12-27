#!/usr/bin/env node
// The wayland-scanner SDL's CMake build runs during Flight's source build (toolchain.cmake names it). Rather than
// generate, it copies the output wayland-scanner 1.23.1 generated from the same protocol XML, kept in
// wayland-protocols/ beside it, so the build needs no wayland-scanner. It checks the XML is the one those files were
// generated from (wayland-protocols/SOURCES.sha256), and fails rather than copy a stale file if SDL's protocols change.
import { copyFileSync, existsSync, readFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { basename, dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const protocols = join(dirname(fileURLToPath(import.meta.url)), 'wayland-protocols');
const args = process.argv.slice(2);
if (args.includes('--version')) {
  // wayland-scanner prints its version to stderr
  console.error('wayland-scanner 1.23.1');
  process.exit(0);
}
const [mode, xml, output] = args;
if (!['client-header', 'private-code', 'public-code', 'code'].includes(mode) || !xml || !output) {
  console.error('usage: wayland-scanner client-header|private-code <protocol.xml> <output>');
  process.exit(1);
}
const name = basename(xml);
const recorded = new Map(readFileSync(join(protocols, 'SOURCES.sha256'), 'utf8').trim().split('\n')
  .map(line => line.split(/\s+/)).map(([hash, file]) => [file, hash]));
const hash = createHash('sha256').update(readFileSync(xml)).digest('hex');
if (recorded.get(name) !== hash) {
  console.error(`wayland-scanner: ${name} is not the protocol the vendored sources in ${protocols} were generated from; ` +
    'regenerate them with wayland-scanner 1.23.1 (see lime/native/thirdparty/sdl-headers/README.md)');
  process.exit(1);
}
const generated = join(protocols, basename(output));
if (!existsSync(generated)) {
  console.error(`wayland-scanner: no vendored ${basename(output)} in ${protocols}`);
  process.exit(1);
}
copyFileSync(generated, output);
