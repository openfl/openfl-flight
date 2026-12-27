#!/usr/bin/env node
// The pkg-config SDL's CMake configure runs during Flight's source build (toolchain.cmake names it): it answers from
// the .pc files in pkgconfig/ beside it, which describe the headers vendored here, so the build needs neither
// pkg-config nor any -dev package. It covers what CMake's FindPkgConfig asks: --version, --exists, --modversion,
// --variable=, and the --cflags and --libs families, with version requirements (name >= 1.0, or name>=1.0).
import { existsSync, readFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const pcdir = join(dirname(fileURLToPath(import.meta.url)), 'pkgconfig');
const options = [];
const words = [];
for (const arg of process.argv.slice(2)) {
  if (arg.startsWith('--')) options.push(arg);
  else words.push(...arg.split(/\s+/).filter(Boolean));
}
if (options.includes('--version')) {
  console.log('0.29.2');
  process.exit(0);
}

// name [op version], as one word (name>=1.0) or three
const requests = [];
for (let i = 0; i < words.length; i++) {
  const joined = /^([^<>=!]+)(<=|>=|=|<|>|!=)(.+)$/.exec(words[i]);
  if (joined) requests.push({ name: joined[1], op: joined[2], version: joined[3] });
  else if (['<=', '>=', '=', '<', '>', '!='].includes(words[i + 1])) {
    requests.push({ name: words[i], op: words[i + 1], version: words[i + 2] });
    i += 2;
  } else requests.push({ name: words[i] });
}

const errors = options.includes('--print-errors') || options.includes('--short-errors');
const modules = [];
for (const request of requests) {
  const module = load(request.name);
  if (!module) {
    if (errors) console.error(`Package ${request.name} was not found in the pkg-config search path.`);
    process.exit(1);
  }
  if (request.op && !satisfies(module.fields.Version, request.op, request.version)) {
    if (errors) console.error(`Requested '${request.name} ${request.op} ${request.version}' but version of ${request.name} is ${module.fields.Version}`);
    process.exit(1);
  }
  modules.push(module);
}
if (options.includes('--exists')) process.exit(0);

const variable = options.find(option => option.startsWith('--variable='));
if (variable) {
  console.log(modules.map(module => module.variables[variable.slice('--variable='.length)] ?? '').join(' '));
  process.exit(0);
}
if (options.includes('--modversion')) {
  for (const module of modules) console.log(module.fields.Version);
  process.exit(0);
}

const cflags = modules.flatMap(module => split(module.fields.Cflags));
const libs = modules.flatMap(module => split(module.fields.Libs));
const out = [];
for (const option of options) {
  if (option === '--cflags') out.push(...cflags);
  else if (option === '--cflags-only-I') out.push(...cflags.filter(flag => flag.startsWith('-I')));
  else if (option === '--cflags-only-other') out.push(...cflags.filter(flag => !flag.startsWith('-I')));
  else if (option === '--libs') out.push(...libs);
  else if (option === '--libs-only-L') out.push(...libs.filter(flag => flag.startsWith('-L')));
  else if (option === '--libs-only-l') out.push(...libs.filter(flag => flag.startsWith('-l')));
  else if (option === '--libs-only-other') out.push(...libs.filter(flag => !flag.startsWith('-L') && !flag.startsWith('-l')));
}
console.log([...new Set(out)].join(' '));

function load(name) {
  const file = join(pcdir, `${name}.pc`);
  if (!existsSync(file)) return null;
  const variables = { pcfiledir: resolve(pcdir) };
  const fields = {};
  const expand = value => value.replace(/\$\{([^}]+)\}/g, (_, key) => variables[key] ?? '');
  for (const line of readFileSync(file, 'utf8').split('\n')) {
    const field = /^([A-Za-z.]+):\s*(.*)$/.exec(line);
    const assignment = /^([A-Za-z_][A-Za-z0-9_.]*)=(.*)$/.exec(line);
    if (field) fields[field[1]] = expand(field[2].trim());
    else if (assignment) variables[assignment[1]] = expand(assignment[2].trim());
  }
  for (const key of Object.keys(variables)) variables[key] = resolvePath(variables[key]);
  return { variables, fields: { ...fields, Cflags: normalize(fields.Cflags ?? '') } };
}

// ${pcfiledir}/.. as a plain absolute path, in variables and in -I flags
function resolvePath(value) {
  return value.startsWith('/') ? resolve(value) : value;
}
function normalize(flags) {
  return split(flags).map(flag => flag.startsWith('-I') ? `-I${resolve(flag.slice(2))}` : flag).join(' ');
}
function split(flags) {
  return (flags ?? '').split(/\s+/).filter(Boolean);
}

function satisfies(have, op, want) {
  const a = have.split('.').map(Number);
  const b = want.split('.').map(Number);
  let order = 0;
  for (let i = 0; i < Math.max(a.length, b.length) && order === 0; i++) order = Math.sign((a[i] ?? 0) - (b[i] ?? 0));
  return { '<': order < 0, '<=': order <= 0, '=': order === 0, '>=': order >= 0, '>': order > 0, '!=': order !== 0 }[op];
}
