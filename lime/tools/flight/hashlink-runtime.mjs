#!/usr/bin/env node
// HashLink's runtime, built from the sources in lime/native/hashlink as stock Lime 8.4 builds it from its hashlink
// submodule (project/BuildHashlink.xml): the hl executable, libhl and the ssl, uv, ui and mysql libraries. It is
// built once into lime-flight's cache and copied beside each HashLink application. Prints the directory that holds it.
//
//   node lime/tools/flight/hashlink-runtime.mjs [--rebuild] [--answer <file>]
//
// Lime's config value HL_PATH, a HashLink build holding hl and libhl, replaces it, as it does in stock Lime.
import { spawn, spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, readdirSync, renameSync, rmSync, statSync, writeFileSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { limeConfig, markCacheUsed, nativeCache, preflight, pruneUnusedCache } from './flight-toolchain.mjs';

const host = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const source = path.join(host, 'native/hashlink');
const thirdparty = path.join(host, 'native/thirdparty');

// libhl under the name HashLink's own builds give it on each system
const libhl = { darwin: 'libhl.dylib', win32: 'libhl.dll' }[process.platform] ?? 'libhl.so';
const hl = process.platform === 'win32' ? 'hl.exe' : 'hl';
// A library finds libhl beside it: $ORIGIN on Linux, @loader_path on macOS
const origin = process.platform === 'darwin' ? '@loader_path' : '$ORIGIN';

/** The files the runtime directory holds; hl and libhl are what HL_PATH must provide */
export const runtimeFiles = [hl, libhl, 'ssl.hdll', 'uv.hdll', 'ui.hdll', 'mysql.hdll'];

/** HashLink's headers (hl.h and those it includes), for libraries built against the runtime */
export const hashLinkInclude = path.join(source, 'src');

function list(directory, filter = name => name.endsWith('.c')) {
  return readdirSync(directory).filter(filter).sort().map(name => path.join(directory, name));
}

// mbedTLS as Lime's native toolkit builds it for ssl.hdll (native-toolkit-mbedtls with mbedtls-flags.xml)
function mbedtlsFiles() {
  const xml = readFileSync(path.join(thirdparty, 'mbedtls-files.xml'), 'utf8');
  return [...xml.matchAll(/<file name="\$\{NATIVE_TOOLKIT_PATH\}\/([^"]+)"/gu)].map(match => path.join(thirdparty, match[1]));
}

function libraries() {
  const src = path.join(source, 'src');
  const std = list(path.join(src, 'std'));
  // pcre2_jit_compile.c includes pcre2_jit_match.c and pcre2_jit_misc.c (stubs without SUPPORT_JIT), as stock's list does
  const pcre = list(path.join(source, 'pcre'), name => name.endsWith('.c') && !/^pcre2_jit_(match|misc)\.c$/u.test(name));
  const libuv = path.join(source, 'libuv');
  const common = ['-O2', '-fPIC', '-I' + src];
  const mac = process.platform === 'darwin';
  // libuv's sources for the system, as its CMake build lists them (the vendored copy holds Linux's and macOS's)
  const uvSystem = mac ? ['bsd-ifaddrs.c', 'darwin.c', 'darwin-proctitle.c', 'fsevents.c', 'kqueue.c', 'proctitle.c', 'random-getentropy.c']
    : ['linux.c', 'procfs-exepath.c', 'proctitle.c', 'random-getrandom.c', 'random-sysctl-linux.c'];
  const uvUnix = ['async.c', 'core.c', 'dl.c', 'fs.c', 'getaddrinfo.c', 'getnameinfo.c', 'loop-watcher.c', 'loop.c', 'pipe.c', 'poll.c',
    'process.c', 'random-devurandom.c', 'signal.c', 'stream.c', 'tcp.c', 'thread.c', 'tty.c', 'udp.c', ...uvSystem];
  return [
    // gc.c includes allocator.c; Lime replaces HashLink's std/sys.c and jit.c with its own
    { name: libhl, shared: true, sources: [path.join(src, 'gc.c'), ...std, path.join(source, 'custom/std/sys.c'), ...pcre],
      flags: [...common, '-std=c11', '-DLIBHL_EXPORTS', '-DHAVE_CONFIG_H', '-DPCRE2_CODE_UNIT_WIDTH=16', '-I' + path.join(source, 'pcre')],
      link: ['-pthread', '-lm', '-ldl', ...(mac ? ['-install_name', '@rpath/' + libhl] : [])] },
    { name: hl, shared: false, sources: ['code.c', 'debugger.c', 'main.c', 'module.c', 'profile.c'].map(name => path.join(src, name))
        .concat(path.join(source, 'custom/jit.c')),
      flags: common, link: ['-lhl', '-lm', '-ldl', '-pthread', `-Wl,-rpath,${origin}`] },
    { name: 'ssl.hdll', shared: true, sources: [path.join(source, 'libs/ssl/ssl.c'), ...mbedtlsFiles()],
      flags: [...common, '-std=c11', '-I' + path.join(thirdparty, 'mbedtls/include'), '-I' + path.join(thirdparty, 'custom/mbedtls'),
        '-DMBEDTLS_USER_CONFIG_FILE=<lime_mbedtls_config.h>'],
      link: ['-lhl', '-pthread'] },
    { name: 'uv.hdll', shared: true, sources: [path.join(source, 'libs/uv/uv.c'), ...list(path.join(libuv, 'src')),
        ...uvUnix.map(name => path.join(libuv, 'src/unix', name))],
      flags: [...common, '-I' + path.join(libuv, 'include'), '-I' + path.join(libuv, 'src'), '-D_FILE_OFFSET_BITS=64', '-D_LARGEFILE_SOURCE',
        ...(mac ? ['-D_DARWIN_UNLIMITED_SELECT=1', '-D_DARWIN_USE_64_BIT_INODE=1'] : ['-D_GNU_SOURCE'])],
      link: ['-lhl', '-pthread', '-ldl', ...(mac ? ['-framework', 'CoreFoundation', '-framework', 'CoreServices'] : [])] },
    { name: 'ui.hdll', shared: true, sources: [path.join(source, 'libs/ui/ui_stub.c')], flags: common, link: ['-lhl'] },
    { name: 'mysql.hdll', shared: true, sources: list(path.join(source, 'libs/mysql')), flags: [...common, '-std=gnu17'], link: ['-lhl'] },
  ];
}

function sourceKey(targets) {
  const hash = createHash('sha256');
  hash.update('flighthost-hashlink-2\n' + (process.env.CC ?? 'cc') + '\n' + compilerVersion() + '\n');
  for (const target of targets) {
    hash.update(target.name + '\n' + target.flags.join(' ') + '\n' + target.link.join(' ') + '\n');
    for (const file of target.sources) hash.update(path.relative(host, file) + '\n').update(readFileSync(file));
  }
  for (const directory of [path.join(source, 'src'), path.join(source, 'pcre'), path.join(source, 'libuv'), path.join(thirdparty, 'custom/mbedtls')])
    for (const file of walk(directory).filter(name => name.endsWith('.h'))) hash.update(path.relative(host, file) + '\n').update(readFileSync(file));
  return hash.digest('hex').slice(0, 16);
}

function walk(directory) {
  return readdirSync(directory).flatMap(name => {
    const file = path.join(directory, name);
    return statSync(file).isDirectory() ? walk(file) : [file];
  });
}

function compilerVersion() {
  const result = spawnSync(process.env.CC ?? 'cc', ['--version'], { encoding: 'utf8' });
  return result.status === 0 ? result.stdout.split('\n')[0] : '';
}

function jobs() {
  const configured = Number(limeConfig('FLIGHT_NATIVE_JOBS'));
  return configured > 0 ? configured : Math.max(1, os.availableParallelism?.() ?? os.cpus().length);
}

function run(command, commandArgs) {
  return new Promise((resolve, reject) => {
    const child = spawn(command, commandArgs, { stdio: ['ignore', 'ignore', 'pipe'] });
    let errors = '';
    child.stderr.on('data', chunk => errors += chunk);
    child.on('error', reject);
    child.on('close', code => code === 0 ? resolve() : reject(new Error(`${command} ${commandArgs.join(' ')}\n${errors}`)));
  });
}

async function build(directory) {
  const cc = process.env.CC ?? 'cc';
  const targets = libraries();
  const objects = path.join(directory, 'obj');
  const work = [];
  for (const target of targets) {
    target.objects = target.sources.map((file, index) => path.join(objects, target.name, `${index}-${path.basename(file, '.c')}.o`));
    target.sources.forEach((file, index) => work.push([target, file, target.objects[index]]));
  }
  for (const target of targets) mkdirSync(path.join(objects, target.name), { recursive: true });
  let next = 0;
  await Promise.all(Array.from({ length: jobs() }, async () => {
    while (next < work.length) {
      const [target, file, object] = work[next++];
      await run(cc, [...target.flags, '-c', file, '-o', object]);
    }
  }));
  // libhl first: everything else links it, as stock's targets do
  for (const target of targets) {
    const output = path.join(directory, target.name);
    // Every library finds libhl beside it, as hl does
    // macOS links a library's unresolved names (hdlls call libhl) at load time, as Linux does
    await run(cc, [...(target.shared ? ['-shared'] : []), ...(target.shared && process.platform === 'darwin' ? ['-undefined', 'dynamic_lookup'] : []),
      ...target.objects, '-o', output, '-L' + directory, ...target.link, ...(target.name === hl ? [] : [`-Wl,-rpath,${origin}`])]);
  }
  rmSync(objects, { recursive: true, force: true });
}

/** The runtime directory: HL_PATH from Lime's config, else the cached build, building it first when it is missing */
export async function hashLinkRuntime({ rebuild = false } = {}) {
  const configured = limeConfig('HL_PATH');
  if (configured) {
    for (const name of [hl, libhl])
      if (!existsSync(path.join(configured, name))) throw new Error(`HL_PATH (${configured}) has no ${name}`);
    return configured;
  }
  // HashLink's JIT (custom/jit.c, as Lime 8.4's) generates x86-64 code, as stock Lime's HashLink build allows on x64 only
  if (process.arch !== 'x64') throw new Error(`HashLink runs on x64 only (its JIT generates x86-64 code); this is ${process.platform} ${process.arch}. Build with hxcpp instead.`);
  // Windows builds HashLink with MSVC and libuv's Windows sources, which lime/native/hashlink does not carry yet
  if (process.platform === 'win32') throw new Error('lime-flight\'s tools build HashLink from source on Linux and macOS; on Windows, set HL_PATH (lime config HL_PATH <dir>) to a HashLink 1.15 build holding hl.exe and libhl.dll, such as a release from https://github.com/HaxeFoundation/hashlink/releases.');
  const targets = libraries();
  const cache = nativeCache();
  const directory = path.join(cache, `hashlink-${sourceKey(targets)}`);
  if (!rebuild && runtimeFiles.every(name => existsSync(path.join(directory, name)))) {
    markCacheUsed(directory);
    return directory;
  }
  preflight();
  process.stderr.write('Building HashLink from source (lime/native/hashlink)...\n');
  const building = `${directory}.building-${process.pid}`;
  rmSync(building, { recursive: true, force: true });
  mkdirSync(building, { recursive: true });
  try {
    await build(building);
    writeFileSync(path.join(building, 'README'), 'HashLink c3f2a156 with Lime 8.4\'s jit.c and std/sys.c, built by lime-flight\'s tools.\n');
    rmSync(directory, { recursive: true, force: true });
    renameSync(building, directory);
  } finally {
    rmSync(building, { recursive: true, force: true });
  }
  markCacheUsed(directory);
  // Another checkout may be running an older runtime: only runtimes unused for two weeks go
  pruneUnusedCache(cache, name => name.startsWith('hashlink-'), directory);
  return directory;
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  try {
    const directory = await hashLinkRuntime({ rebuild: process.argv.includes('--rebuild') });
    // --answer <file>: the directory goes to that file, so a caller can leave the build's output on the terminal
    const answer = process.argv.indexOf('--answer');
    if (answer > 0) writeFileSync(process.argv[answer + 1], directory + '\n');
    else process.stdout.write(directory + '\n');
  } catch (error) {
    process.stderr.write(`${error.message}\n`);
    process.exit(1);
  }
}
