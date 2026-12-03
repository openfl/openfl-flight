import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, readdirSync, realpathSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

const repo = path.resolve(import.meta.dirname, '..');
const publicRoot = path.join(repo, 'src/openfl');
const snapshot = path.join(repo, 'test/fixtures/openfl-9.5.2-public-api.json');
const sourcePin = path.join(repo, 'test/harness/openfl-9.5.2-source.sha256');
const expectedDigest = existsSync(sourcePin) ? readFileSync(sourcePin, 'utf8').trim() : null;
const allowList = JSON.parse(readFileSync(path.join(repo, 'test/fixtures/openfl-public-api-allowlist.json'), 'utf8'));
const [npmDirectory, reportPath, mode] = process.argv.slice(2);
if (!npmDirectory || !reportPath || (mode && mode !== '--write-snapshot')) {
  throw new Error('Usage: node scripts/check-public-api.mjs <npm reference> <report file> [--write-snapshot]');
}
const npmRoot = path.resolve(npmDirectory);
const npm = JSON.parse(readFileSync(path.join(npmRoot, 'package.json'), 'utf8'));
if (npm.name !== 'openfl' || npm.version !== '9.5.2') throw new Error('Use the published OpenFL 9.5.2 npm reference.');

const sourceDirectory = process.env.OPENFL_952_HAXELIB || findInstalledReference();
const js = ['-js', '/dev/null', '-D', 'html5'];
const web = [...js, '-D', 'flight_esm', '-D', 'openfl_flight_web'];
const desktop = ['-D', 'desktop', '-D', 'openfl_flight_native_host', '-D', 'openfl_flight_desktop_text'];
const profiles = {
  javascript: { reference: js, adapter: web },
  hashlink: { reference: ['-hl', '/dev/null', '-D', 'desktop'], adapter: ['-hl', '/dev/null', ...desktop] },
  hxcpp: { reference: ['-cpp', '/dev/null', '-D', 'desktop'], adapter: ['-cpp', '/dev/null', ...desktop] },
  flash: { reference: ['-swf', '/dev/null'], adapter: ['-swf', '/dev/null'] },
  air: { reference: ['-swf', '/dev/null', '-D', 'air'], adapter: ['-swf', '/dev/null', '-D', 'air'] },
  mobile: { reference: ['-cpp', '/dev/null', '-D', 'mobile', '-D', 'lime'], adapter: ['-cpp', '/dev/null', '-D', 'mobile', '-D', 'lime'] },
  eval: { reference: [], adapter: [] },
};

let reference;
if (sourceDirectory) {
  const root = realpathSync(sourceDirectory);
  const metadata = JSON.parse(readFileSync(path.join(root, 'haxelib.json'), 'utf8'));
  if (metadata.name !== 'openfl' || metadata.version !== '9.5.2' || root === realpathSync(repo)) {
    throw new Error('OPENFL_952_HAXELIB must point to the actual OpenFL 9.5.2 source, outside the adapter checkout.');
  }
  const rootSource = path.join(root, metadata.classPath || 'src', 'openfl');
  const sourceSha256 = sourceDigest(rootSource);
  verifyDigest(sourceSha256);
  reference = { version: '9.5.2', sourceSha256, profiles: collectProfiles(rootSource, 'reference') };
} else if (existsSync(snapshot)) {
  reference = JSON.parse(readFileSync(snapshot, 'utf8'));
  if (reference.version !== '9.5.2' || Object.keys(profiles).some(profile => {
    const surface = reference.profiles?.[profile];
    return !surface?.declarations || !Array.isArray(surface.secondaryTypes);
  }))
    throw new Error('OpenFL public API snapshot is missing a required profile or has the wrong version.');
  verifyDigest(reference.sourceSha256);
}
if (mode === '--write-snapshot') {
  if (!sourceDirectory) throw new Error('Set OPENFL_952_HAXELIB to the actual release source before creating the snapshot.');
  writeFileSync(snapshot, JSON.stringify(reference, null, 2) + '\n');
}

const differences = [];
const advisory = [];
if (reference) {
  const actual = collectProfiles(publicRoot, 'adapter');
  for (const profile of Object.keys(profiles)) compare(profile, reference.profiles[profile], actual[profile]);
  if (!sourceDirectory) {
    const declarations = await collectTypeScript(path.join(npmRoot, 'lib/openfl'));
    compare('npm TypeScript', { declarations }, actual.javascript, true, false);
  }
} else {
  differences.push('INCOMPLETE: Full OpenFL 9.5.2 haxelib source or its generated snapshot is required.');
  differences.push('The following published npm comparisons lack the full Haxe platform surface.');
  const shipped = path.join(npmRoot, 'lib/openfl');
  const externs = collect(shipped, js);
  const actual = collect(publicRoot, web);
  compare('npm Haxe externs', externs, actual, true);
  compare('npm TypeScript', await collectTypeScript(shipped), actual, true);
}
const report = [
  differences.length ? differences.join('\n') : 'PASS OpenFL 9.5.2 public declarations',
  ...(advisory.length ? ['Non-failing differences', advisory.join('\n')] : []),
].join('\n\n') + '\n';
mkdirSync(path.dirname(path.resolve(reportPath)), { recursive: true });
writeFileSync(reportPath, report);
console.log(differences.length ? `OpenFL public API check failed. Full diff: ${reportPath}` : report.trim());
if (differences.length) process.exitCode = 1;

function publicFiles(root, suffix) {
  return readdirSync(root, { recursive: true, withFileTypes: true })
    .filter(entry => entry.isFile() && entry.name.endsWith(suffix))
    .map(entry => path.join(entry.parentPath, entry.name))
    .filter(file => !path.relative(root, file).split(path.sep).some(part => part.startsWith('_')))
    .sort();
}

function findInstalledReference() {
  const resolved = spawnSync('haxelib', ['libpath', 'openfl:9.5.2'], { cwd: repo, encoding: 'utf8' });
  if (resolved.status !== 0 || !resolved.stdout.trim()) return null;
  const root = realpathSync(resolved.stdout.trim());
  const manifest = path.join(root, 'haxelib.json');
  if (root === realpathSync(repo) || !existsSync(manifest)) return null;
  const metadata = JSON.parse(readFileSync(manifest, 'utf8'));
  return metadata.name === 'openfl' && metadata.version === '9.5.2' ? root : null;
}

function sourceDigest(root) {
  const hash = (data) => createHash('sha256').update(data).digest('hex');
  const files = readdirSync(root, { recursive: true, withFileTypes: true })
    .filter(entry => entry.isFile())
    .map(entry => path.relative(root, path.join(entry.parentPath, entry.name)).split(path.sep).join('/'))
    .sort();
  return hash(files.map(file => file + '\0' + hash(readFileSync(path.join(root, file)))).join('\n'));
}

function verifyDigest(digest) {
  if (expectedDigest !== null && digest !== expectedDigest)
    throw new Error('OpenFL public API source hash does not match the verified capture source pin.');
}

function collectProfiles(root, side) {
  return Object.fromEntries(Object.entries(profiles).map(([profile, flags]) => [profile, collect(root, flags[side])]));
}

function collect(root, flags) {
  const surface = {};
  const secondaryTypes = new Set();
  for (const file of publicFiles(root, '.hx')) {
    const source = readFileSync(file, 'utf8');
    const output = spawnSync(process.env.HAXE_COMMAND || 'haxe', [...flags, '--display', file + '@0@module-symbols'], {
      cwd: repo, encoding: 'utf8', maxBuffer: 8 * 1024 * 1024,
    });
    if (output.status !== 0) throw new Error(`Could not parse ${file}: ${output.stderr || output.error}`);
    const result = JSON.parse(output.stdout.trim() || output.stderr.trim());
    const symbols = result.flatMap(module => module.symbols || []);
    const { tokens, starts } = scan(source);
    const types = new Map();
    for (const symbol of symbols) {
      const start = offset(symbol.range.start, starts);
      const end = offset(symbol.range.end, starts);
      const header = declaration(tokens, start, end);
      if (/^(?:private |extern |final |abstract |enum )*(?:class|interface|enum|abstract|typedef)\b/.test(header) &&
          !header.startsWith('private ')) {
        const name = [symbol.containerName, symbol.name].filter(Boolean).join('.');
        types.set(name, header);
        if (symbol.name !== path.basename(file, '.hx')) secondaryTypes.add(name);
        add(surface, name, header);
      }
    }
    for (const symbol of symbols) {
      const owner = types.get(symbol.containerName);
      if (!owner) continue;
      const start = offset(symbol.range.start, starts);
      const header = declaration(tokens, start, offset(symbol.range.end, starts));
      if (header.startsWith('private ')) continue;
      const explicit = /^(?:\w+ )*public\b/.test(header);
      const implicit = /^(?:extern |enum |abstract )*(?:enum|interface)\b|^extern class\b/.test(owner)
        || owner.startsWith('enum abstract ');
      if (explicit || implicit) add(surface, symbol.containerName + '.' + symbol.name, header);
    }
  }
  return { declarations: Object.fromEntries(Object.keys(surface).sort().map(key => [key, surface[key].sort()])),
    secondaryTypes: [...secondaryTypes].sort() };
}

function scan(source) {
  const starts = [0];
  for (let i = 0; i < source.length; i++) if (source[i] === '\n') starts.push(i + 1);
  const tokens = [];
  const token = /\/\*[\s\S]*?\*\/|\/\/[^\n]*|^[ \t]*#\s*(?:if|elseif|else|end|error|line)\b[^\n]*|#(?:if|elseif)\s+(?:\([^\n]*?\)|!?[\w.]+)|#(?:else|end)\b|~\/(?:\\.|[^\/\n])+\/[a-z]*|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|@:[\w.]+|[A-Za-z_$][\w$]*|\d+(?:\.\d+)?|->|[^\s]/gm;
  for (const match of source.matchAll(token)) {
    if (!/^\s*(?:\/\/|\/\*|#)/.test(match[0])) tokens.push({ text: match[0], start: match.index, end: match.index + match[0].length });
  }
  return { tokens, starts };
}

function offset(position, starts) {
  return starts[position.line] + position.character;
}

function declaration(tokens, start, end) {
  let low = 0;
  let high = tokens.length;
  while (low < high) {
    const middle = (low + high) >> 1;
    if (tokens[middle].start < start) low = middle + 1;
    else high = middle;
  }
  const before = [];
  let previous = low - 1;
  while (previous >= 0) {
    const last = previous;
    if (tokens[previous].text === ')') {
      let depth = 1;
      while (previous > 0 && depth > 0) {
        const text = tokens[--previous].text;
        if (text === ')') depth++;
        if (text === '(') depth--;
      }
      previous--;
    }
    if (previous < 0 || !tokens[previous].text.startsWith('@:')) break;
    before.unshift(tokens.slice(previous, last + 1).map(token => token.text).join(' '));
    previous--;
  }
  const header = [];
  const levels = [];
  for (let index = low; index < tokens.length && tokens[index].start < end; index++) {
    const value = tokens[index].text;
    if (levels.length === 0) {
      const previous = header.at(-1);
      if ([';', 'return', 'throw', 'switch'].includes(value)) break;
      if (value === '=' && !header.includes('typedef')) break;
      if (value === '{' && ![':', '->', '='].includes(previous)) break;
    }
    if (['(', '[', '<', '{'].includes(value)) levels.push(value);
    const opening = { ')': '(', ']': '[', '>': '<', '}': '{' }[value];
    if (opening && levels.at(-1) === opening) levels.pop();
    header.push(value);
  }
  const signature = header.join(' ');
  // Haxe outline ranges start after annotations. Keep these in the recorded declaration.
  return before.length ? signature + ' [' + before.join(' ') + ']' : signature;
}

function add(surface, name, signature) {
  const signatures = surface[name] ??= [];
  if (!signatures.includes(signature)) signatures.push(signature);
}

function compare(profile, expected, actual, incomplete = false, reportUnverified = true) {
  const reference = expected.declarations;
  const flight = actual.declarations;
  const internal = new Set([...(expected.secondaryTypes ?? []), ...(actual.secondaryTypes ?? [])]);
  for (const [name, signatures] of Object.entries(reference)) {
    if (signatures.every(isHidden)) internal.add(name);
  }

  function report(kind, name, detail) {
    const owner = name.slice(0, name.lastIndexOf('.'));
    const entry = `${kind} [${profile}] ${name}${detail}`;
    if (internal.has(name) || internal.has(owner)) advisory.push(entry + ' [internal]');
    else if (isAllowed(name, kind, reference[name], flight[name])) {
      advisory.push(entry + ` [${allowList[name].reason}]`);
    } else differences.push(entry);
  }

  for (const [name, signatures] of Object.entries(reference)) {
    if (!(name in flight)) report('MISSING', name, `: ${signatures.join(' | ')}`);
    else if (!incomplete && JSON.stringify(signatures) !== JSON.stringify(flight[name])) {
      const detail = `\n  OpenFL: ${signatures.join(' | ')}\n  Flight: ${flight[name].join(' | ')}`;
      if (JSON.stringify(comparable(signatures)) === JSON.stringify(comparable(flight[name]))) {
        advisory.push(`CHANGED [${profile}] ${name}${detail} [implementation metadata]`);
      } else report('CHANGED', name, detail);
    } else if (incomplete && profile === 'npm Haxe externs' && signatureShapes(signatures).join('|') !== signatureShapes(flight[name]).join('|')) {
      report('CHANGED', name, `\n  OpenFL: ${signatures.join(' | ')}\n  Flight: ${flight[name].join(' | ')}`);
    }
  }
  for (const [name, signatures] of Object.entries(flight)) {
    if (!(name in reference) && (!incomplete || (reportUnverified && profile === 'npm TypeScript'))) {
      report(incomplete ? 'UNVERIFIED' : 'ADDED', name, `: ${signatures.join(' | ')}`);
    }
  }
}

function isAllowed(name, kind, expected, actual) {
  const exception = allowList[name];
  if (!exception?.kinds.includes(kind)) return false;
  if (!exception.signatures) return true;
  return JSON.stringify(comparable(expected)) === JSON.stringify([exception.signatures.openfl])
    && JSON.stringify(comparable(actual)) === JSON.stringify([exception.signatures.flight]);
}

function isHidden(signature) {
  const metadata = signature.match(/ \[@:.*\]$/)?.[0] ?? '';
  return /@:noCompletion\b|@:dox \( hide \)/.test(metadata);
}

function comparable(signatures) {
  return [...new Set(signatures.map(signature => signature.replace(/ \[(@:.*)\]$/, (_, metadata) => {
    const publicMetadata = metadata.split(/ (?=@:)/).filter(annotation =>
      !/^@:(?:access|allow|fileXml|noDebug|autoBuild)\b/.test(annotation));
    return publicMetadata.length ? ` [${publicMetadata.join(' ')}]` : '';
  })))].sort();
}

function signatureShapes(signatures) {
  return [...new Set(signatures.map(s => s.replace(/ \[@:.*$/, '').replace(/^extern /, '')))].sort();
}

async function collectTypeScript(root) {
  if (!process.env.FLIGHT_HX_ROOT) throw new Error('Set FLIGHT_HX_ROOT for the pinned TypeScript parser.');
  const { default: ts } = await import(pathToFileURL(path.join(process.env.FLIGHT_HX_ROOT, 'node_modules/typescript/lib/typescript.js')));
  const surface = {};
  for (const file of publicFiles(root, '.d.ts')) {
    const text = readFileSync(file, 'utf8');
    const source = ts.createSourceFile(file, text, ts.ScriptTarget.Latest, true);
    const namespace = 'openfl.' + path.relative(root, path.dirname(file)).split(path.sep).filter(Boolean).join('.');
    source.forEachChild(visit);
    function visit(node) {
      if ([ts.SyntaxKind.ClassDeclaration, ts.SyntaxKind.InterfaceDeclaration, ts.SyntaxKind.EnumDeclaration].includes(node.kind)
          && node.name) {
        const owner = [namespace.replace(/\.$/, ''), node.name.getText(source)].join('.');
        add(surface, owner, node.name.getText(source));
        for (const member of node.members) {
          if (member.modifiers?.some(modifier => [ts.SyntaxKind.PrivateKeyword, ts.SyntaxKind.ProtectedKeyword].includes(modifier.kind))) continue;
          const name = member.name?.getText(source) ?? (ts.isConstructorDeclaration(member) ? 'new' : null);
          if (name && !name.startsWith('__')) add(surface, owner + '.' + name, member.getText(source).replace(/\s+/g, ' '));
        }
        return;
      }
      node.forEachChild(visit);
    }
  }
  return surface;
}
