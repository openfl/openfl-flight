import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, realpathSync, rmSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { publishedModules } from './npm/public-modules.mjs';
import os from 'node:os';
import { pathToFileURL } from 'node:url';

const repo = path.resolve(import.meta.dirname, '..');
const publicRoot = path.join(repo, 'openfl/src/openfl');
const openflLibrary = path.join(repo, 'openfl');
const snapshot = path.join(repo, 'test/fixtures/openfl-9.5.2-public-api.json');
const sourcePin = path.join(repo, 'test/harness/openfl-9.5.2-source.sha256');
const expectedDigest = existsSync(sourcePin) ? readFileSync(sourcePin, 'utf8').trim() : null;
const allowList = JSON.parse(readFileSync(path.join(repo, 'test/fixtures/openfl-public-api-allowlist.json'), 'utf8'));
// OpenFL 9.6 API is additive: a declaration absent from 9.5.2 passes only when it matches the pinned 9.6.0-dev snapshot.
const openfl96Snapshot = path.join(repo, 'test/fixtures/openfl-9.6.0-dev-public-api.json');
const openfl96 = existsSync(openfl96Snapshot) ? JSON.parse(readFileSync(openfl96Snapshot, 'utf8')) : null;
const limeRoute = ['--lime-reference', '--lime-api'].includes(process.argv[2]) ? process.argv[2] : null;
const openfl96Reference = process.argv[2] === '--openfl-96-reference';
const args = process.argv.slice(limeRoute || openfl96Reference ? 3 : 2);
const versionOption = limeRoute ? args.indexOf('--lime-version') : -1;
const limeVersion = versionOption < 0 ? '8.3.2' : args.splice(versionOption, 2)[1];
const [sourceDirectory, reportPath, mode, npmArtifact] = args;
const differences = [];
const advisory = [];
if (openfl96Reference) {
  if (!sourceDirectory || !reportPath || mode !== '--write-snapshot' || npmArtifact) {
    throw new Error('Usage: node scripts/check-public-api.mjs --openfl-96-reference <pinned OpenFL source> <report file> --write-snapshot');
  }
  writeOpenfl96Snapshot();
} else if (limeRoute) {
  if (!sourceDirectory || !reportPath || args.length > 3 || !['8.3.2', '8.4.0-rc.1'].includes(limeVersion) ||
      (mode && (mode !== '--write-snapshot' || limeRoute !== '--lime-reference'))) {
    throw new Error('Usage: node scripts/check-public-api.mjs --lime-reference <pinned Lime root> <report file> [--write-snapshot], or --lime-api <candidate root> <report file>. Both accept --lime-version <version>.');
  }
  checkLime();
} else {
  if (!sourceDirectory || !reportPath || (mode === '--npm-artifact' ? !npmArtifact : (npmArtifact || (mode && mode !== '--write-snapshot')))) {
    throw new Error('Usage: node scripts/check-public-api.mjs <npm reference> <report file> [--write-snapshot | --npm-artifact <built package>]');
  }
  const npmRoot = path.resolve(sourceDirectory);
  const npm = JSON.parse(readFileSync(path.join(npmRoot, 'package.json'), 'utf8'));
  if (npm.name !== 'openfl' || npm.version !== '9.5.2') throw new Error('Use the published OpenFL 9.5.2 npm reference.');
  if (mode === '--npm-artifact') await checkNpm(npmRoot);
  else checkHaxe(npmRoot);
}

async function checkNpm(npmRoot) {
  const referenceRoot = path.join(npmRoot, 'lib/openfl');
  const published = { declarations: await collectTypeScript(referenceRoot) };
  const files = [...publishedModules(referenceRoot, '.js'), ...publishedModules(referenceRoot, '.d.ts')];
  for (const [profile, directory] of [['npm CommonJS TypeScript', 'lib'], ['npm ESM TypeScript', 'lib-esm']]) {
    const builtRoot = path.join(npmArtifact, directory, 'openfl');
    const built = { declarations: await collectTypeScript(builtRoot) };
    for (const file of files) {
      if (!existsSync(path.join(builtRoot, file))) differences.push(`MISSING MODULE [${profile}] ${file}`);
    }
    compare(profile, published, built);
  }
  writeReport('PASS OpenFL 9.5.2 npm TypeScript declarations');
}

function checkLime() {
  const root = realpathSync(sourceDirectory);
  const metadata = JSON.parse(readFileSync(path.join(root, 'haxelib.json'), 'utf8'));
  const source = realpathSync(path.join(root, metadata.classPath || 'src', 'lime'));
  const pinned = readFileSync(path.join(repo, `test/harness/lime-${limeVersion}-source.sha256`), 'utf8').trim();
  const snapshotVersion = limeVersion === '8.4.0-rc.1' ? '8.4.0' : limeVersion;
  const fixture = path.join(repo, `test/fixtures/lime-${snapshotVersion}-public-api.json`);
  let summary = [];
  const profiles = {
    javascript: ['-js', '/dev/null', '-D', 'html5', '-D', 'lime_webgl'],
    hashlink: ['-hl', '/dev/null', '-D', 'desktop', '-D', 'linux', '-D', 'lime_cffi', '-D', 'lime_opengl'],
    hxcpp: ['-cpp', '/dev/null', '-D', 'desktop', '-D', 'linux', '-D', 'lime_cffi', '-D', 'lime_opengl'],
    flash: ['-swf', '/dev/null'],
    air: ['-swf', '/dev/null', '-D', 'air'],
    mobile: ['-cpp', '/dev/null', '-D', 'mobile', '-D', 'android', '-D', 'lime_cffi', '-D', 'lime_opengles'],
    eval: ['--interp'],
  };
  if (limeRoute === '--lime-reference') {
    if (metadata.name !== 'lime' || metadata.version !== limeVersion ||
        source.startsWith(path.join(repo, 'lime') + path.sep) ||
        sourceDigest(source) !== pinned) {
      throw new Error(`Lime reference must be the pinned Lime ${limeVersion} release source.`);
    }
  }
  const actual = Object.fromEntries(Object.entries(profiles).map(([profile, flags]) => {
    const flightHost = limeRoute === '--lime-api' && (profile === 'hashlink' || profile === 'hxcpp')
      ? ['-D', 'openfl_flight_native_host'] : [];
    const compilerFlags = ['-D', `lime=${limeVersion}`, ...flags, ...flightHost];
    const surface = collect(source, compilerFlags);
    if (limeRoute === '--lime-api') addSharedLimeAliasMembers(surface, root, compilerFlags);
    return [profile, surface];
  }));
  if (mode === '--write-snapshot') {
    writeFileSync(fixture, JSON.stringify({ version: limeVersion, sourceSha256: pinned, profiles: actual }, null, 2) + '\n');
  } else {
    const reference = JSON.parse(readFileSync(fixture, 'utf8'));
    if (reference.version !== limeVersion || reference.sourceSha256 !== pinned) throw new Error('Lime API snapshot source pin mismatch.');
    for (const profile of Object.keys(profiles)) compare(profile, reference.profiles[profile], actual[profile]);
    summary = [
      ...limeCoverage('hxcpp', reference.profiles.hxcpp, actual.hxcpp),
      '',
      ...limeCoverage('JavaScript', reference.profiles.javascript, actual.javascript),
    ];
    if (limeRoute === '--lime-api') summary.push('', 'Coverage resolves shared alias types and members to their target declarations.');
  }
  writeReport(`PASS Lime ${limeVersion} public Haxe declarations`, summary);
}

function addSharedLimeAliasMembers(surface, root, flags) {
  const sharedDirectory = path.join(path.dirname(root), 'host', 'src', 'flighthost');
  if (!existsSync(sharedDirectory)) return;
  const sharedRoot = realpathSync(sharedDirectory);
  const aliases = [];
  for (const [name, signatures] of Object.entries(surface.declarations)) {
    if (signatures.length !== 1) continue;
    const [signature] = signatures;
    const alias = /^typedef (\w+)( < [\w ,]+ >)? = flighthost \. \1( < [\w ,]+ >)?$/.exec(signature);
    let targetName;
    if (alias && alias[2] === alias[3] && name.split('.').at(-1) === alias[1]) {
      targetName = alias[1];
    } else if (name === 'lime.app.Event' && signature === 'class Event < T > [@:genericBuild ( flighthost . EventMacro . alias ( ) )]') {
      // This macro resolves the public Event specialization from the shared template.
      targetName = 'Event';
    }
    if (!targetName) continue;
    const file = path.join(sharedRoot, targetName + '.hx');
    if (existsSync(file)) aliases.push({ name, file, target: `flighthost.${targetName}` });
  }
  if (aliases.length === 0) return;

  const files = [...new Set(aliases.map(alias => alias.file))];
  const shared = collect(sharedRoot, flags, files).declarations;
  surface.aliasDeclarations = {};
  for (const { name, target } of aliases) {
    if (shared[target]) surface.aliasDeclarations[name] = shared[target];
    const prefix = `${target}.`;
    for (const [member, signatures] of Object.entries(shared)) {
      if (member.startsWith(prefix)) surface.declarations[name + member.slice(target.length)] = signatures;
    }
  }
}

function limeCoverage(profile, reference, candidate) {
  const owners = { builder: [0, 0], builder2: [0, 0], builder3: [0, 0], integration: [0, 0] };
  const packages = new Map();
  const devices = /^(Gamepad|GamepadAxis|GamepadButton|Haptic|Joystick|JoystickHatPosition|Touch)$/u;
  const asyncTypes = /^(Event|Future|Promise|Timer|Thread|Worker)/u;
  for (const [name, signatures] of Object.entries(reference.declarations)) {
    const [, namespace, type] = name.split('.');
    const owner = limeVersion === '8.3.2'
      ? namespace === 'tools' ? 'integration'
        : namespace === 'graphics' || namespace === 'math' ? 'builder'
        : namespace === 'media' || namespace === 'ui' && devices.test(type) ? 'builder2' : 'builder3'
      : namespace === 'graphics' || namespace === 'math' ? 'builder'
        : namespace === 'ui' || namespace === 'app' && !asyncTypes.test(type) ? 'builder2' : 'builder3';
    const count = owners[owner];
    const actual = comparable([...(candidate.declarations[name] ?? []), ...(candidate.aliasDeclarations?.[name] ?? [])]);
    const expected = comparable(signatures);
    const present = expected.filter(signature => actual.includes(signature)).length;
    count[0] += present;
    count[1] += expected.length;
    const packageName = name.slice(0, name.search(/\.[A-Z]/u));
    const packageCount = packages.get(packageName) ?? [0, 0];
    packageCount[0] += present;
    packageCount[1] += expected.length;
    packages.set(packageName, packageCount);
  }
  return [
    `Lime public API coverage (${profile})`,
    ...coverageTable('Owner', Object.entries(owners)),
    ...(limeVersion === '8.3.2' ? [] : ['', ...coverageTable('Package', [...packages].sort())]),
  ];
}

function coverageTable(heading, entries) {
  return [
    `| ${heading} | lime-flight present | Lime ${limeVersion} expected | Missing or changed |`,
    '| --- | ---: | ---: | ---: |',
    ...entries.map(([name, [present, expected]]) => `| ${name} | ${present} | ${expected} | ${expected - present} |`),
  ];
}

function openflProfiles() {
  const js = ['-js', '/dev/null', '-D', 'html5'];
  const web = [...js, '-D', 'flight_esm', '-D', 'openfl_flight_web'];
  const desktop = ['-D', 'desktop', '-D', 'openfl_flight_native_host', '-D', 'openfl_flight_desktop_text'];
  return {
    javascript: { reference: js, adapter: web },
    hashlink: { reference: ['-hl', '/dev/null', '-D', 'desktop'], adapter: ['-hl', '/dev/null', ...desktop] },
    hxcpp: { reference: ['-cpp', '/dev/null', '-D', 'desktop'], adapter: ['-cpp', '/dev/null', ...desktop] },
    flash: { reference: ['-swf', '/dev/null'], adapter: ['-swf', '/dev/null'] },
    air: { reference: ['-swf', '/dev/null', '-D', 'air'], adapter: ['-swf', '/dev/null', '-D', 'air'] },
    mobile: { reference: ['-cpp', '/dev/null', '-D', 'mobile', '-D', 'lime'], adapter: ['-cpp', '/dev/null', '-D', 'mobile', '-D', 'lime'] },
    eval: { reference: ['--interp'], adapter: ['--interp'] },
  };
}

function writeOpenfl96Snapshot() {
  const sources = JSON.parse(readFileSync(path.join(repo, 'test/harness/vendored-sources.json'), 'utf8'));
  const pin = sources['openfl-9.6.0-dev-ca023f9'];
  const root = realpathSync(sourceDirectory);
  const metadata = JSON.parse(readFileSync(path.join(root, 'haxelib.json'), 'utf8'));
  const source = path.join(root, metadata.classPath || 'src', 'openfl');
  const sourceSha256 = sourceDigest(source);
  if (metadata.name !== 'openfl' || sourceSha256 !== pin.sourceSha256) {
    throw new Error(`OpenFL 9.6.0-dev source does not match ${pin.commit}`);
  }
  const profiles = collectProfiles(openflProfiles(), source, 'reference');
  const reference = { version: '9.6.0-dev', commit: pin.commit, sourceSha256, profiles };
  const destination = path.join(repo, 'test/fixtures/openfl-9.6.0-dev-public-api.json');
  writeFileSync(destination, JSON.stringify(reference, null, 2) + '\n');
  writeReport('PASS pinned OpenFL 9.6.0-dev public Haxe declarations',
    Object.entries(profiles).map(([name, profile]) => `${name}: ${Object.keys(profile.declarations).length} declarations`));
}

function checkHaxe(npmRoot) {
  const sourceDirectory = process.env.OPENFL_952_HAXELIB || findInstalledReference();
  const profiles = openflProfiles();
  const js = profiles.javascript.reference;
  const web = profiles.javascript.adapter;

  let reference;
  if (sourceDirectory) {
    const root = realpathSync(sourceDirectory);
    const metadata = JSON.parse(readFileSync(path.join(root, 'haxelib.json'), 'utf8'));
    if (metadata.name !== 'openfl' || metadata.version !== '9.5.2' || root === realpathSync(repo) || root === realpathSync(openflLibrary)) {
      throw new Error('OPENFL_952_HAXELIB must point to the actual OpenFL 9.5.2 source, outside the adapter checkout.');
    }
    const rootSource = path.join(root, metadata.classPath || 'src', 'openfl');
    const sourceSha256 = sourceDigest(rootSource);
    verifyDigest(sourceSha256);
    reference = { version: '9.5.2', sourceSha256, profiles: collectProfiles(profiles, rootSource, 'reference') };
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

  if (reference) {
    const actual = collectProfiles(profiles, publicRoot, 'adapter');
    for (const profile of Object.keys(profiles)) compare(profile, reference.profiles[profile], actual[profile]);
  } else {
    differences.push('INCOMPLETE: Full OpenFL 9.5.2 haxelib source or its generated snapshot is required.');
    differences.push('The following published npm comparisons lack the full Haxe platform surface.');
    const shipped = path.join(npmRoot, 'lib/openfl');
    const externs = collect(shipped, js);
    const actual = collect(publicRoot, web);
    compare('npm Haxe externs', externs, actual, true);
  }
  writeReport('PASS OpenFL 9.5.2 public Haxe declarations');
}

function writeReport(passMessage, summary = []) {
  const report = [
    ...(summary.length ? [summary.join('\n')] : []),
    differences.length ? differences.join('\n') : passMessage,
    ...(advisory.length ? ['Non-failing differences', advisory.join('\n')] : []),
  ].join('\n\n') + '\n';
  mkdirSync(path.dirname(path.resolve(reportPath)), { recursive: true });
  writeFileSync(reportPath, report);
  console.log(differences.length ? `OpenFL public API check failed. Full diff: ${reportPath}` : passMessage);
  if (differences.length) process.exitCode = 1;
}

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
  if (root === realpathSync(repo) || root === realpathSync(openflLibrary) || !existsSync(manifest)) return null;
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

function collectProfiles(profiles, root, side) {
  return Object.fromEntries(Object.entries(profiles).map(([profile, flags]) => [profile, collect(root, flags[side])]));
}

function collect(root, flags, files = publicFiles(root, '.hx')) {
  const surface = {};
  const secondaryTypes = new Set();
  const defines = compilerDefines(flags);
  for (const file of files) {
    const source = readFileSync(file, 'utf8');
    const output = spawnSync(process.env.HAXE_COMMAND || 'haxe', [...flags, '--display', file + '@0@module-symbols'], {
      cwd: repo, encoding: 'utf8', maxBuffer: 8 * 1024 * 1024,
    });
    if (output.status !== 0) throw new Error(`Could not parse ${file}: ${output.stderr || output.error}`);
    const result = JSON.parse(output.stdout.trim() || output.stderr.trim());
    const symbols = result.flatMap(module => module.symbols || []);
    const { tokens, starts } = scan(source, defines);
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

function compilerDefines(flags) {
  const temporary = mkdtempSync(path.join(os.tmpdir(), 'openfl-api-defines-'));
  try {
    writeFileSync(path.join(temporary, 'OpenflApiDefines.hx'), `class OpenflApiDefines {
      static function main() {}
      public static macro function report() {
        Sys.println(haxe.Json.stringify(haxe.macro.Context.getDefines()));
        return macro null;
      }
    }`);
    const output = spawnSync(process.env.HAXE_COMMAND || 'haxe',
      [...flags, '-cp', temporary, '-main', 'OpenflApiDefines', '--macro', 'OpenflApiDefines.report()', '--no-output'],
      { cwd: repo, encoding: 'utf8' });
    if (output.status !== 0) throw new Error(output.stderr || output.error);
    return JSON.parse(output.stdout);
  } finally {
    rmSync(temporary, { recursive: true, force: true });
  }
}

function scan(source, defines) {
  const starts = [0];
  for (let i = 0; i < source.length; i++) if (source[i] === '\n') starts.push(i + 1);
  const tokens = [];
  const branches = [];
  let active = true;
  const token = /\/\*[\s\S]*?\*\/|\/\/[^\n]*|#(?:if|elseif|else|end|error|line)\b|~\/(?:\\.|[^\/\n])+\/[a-z]*|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|@:[\w.]+|[A-Za-z_$][\w$]*|0x[\da-fA-F]+|\d+(?:\.\d+)?|->|[^\s]/g;
  let match;
  while ((match = token.exec(source))) {
    const value = match[0];
    if (value === '#if' || value === '#elseif') {
      const condition = conditionalText(source.slice(token.lastIndex));
      token.lastIndex += condition.length;
      if (value === '#if') branches.push({ parent: active, matched: false });
      const branch = branches.at(-1);
      active = branch.parent && !branch.matched && evaluateCondition(condition, defines);
      branch.matched ||= active;
    } else if (value === '#else') {
      const branch = branches.at(-1);
      active = branch.parent && !branch.matched;
      branch.matched = true;
    } else if (value === '#end') {
      active = branches.pop().parent;
    } else if (value === '#error' || value === '#line') {
      const newline = source.indexOf('\n', token.lastIndex);
      token.lastIndex = newline === -1 ? source.length : newline;
    } else if (active && !value.startsWith('//') && !value.startsWith('/*')) {
      tokens.push({ text: value, start: match.index, end: token.lastIndex });
    }
  }
  return { tokens, starts };
}

function conditionalText(text) {
  const first = text.match(/^\s*[!]*\s*(?:[\w.]+|\()/)?.[0];
  if (!first) throw new Error('Cannot read Haxe conditional: ' + text.slice(0, 100));
  if (!first.endsWith('(')) return first;
  let depth = 1;
  const tokens = /"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|[()]/g;
  tokens.lastIndex = first.length;
  let token;
  while ((token = tokens.exec(text))) {
    if (token[0] === '(') depth++;
    if (token[0] === ')' && --depth === 0) return text.slice(0, tokens.lastIndex);
  }
  throw new Error('Unterminated Haxe conditional: ' + text.slice(0, 100));
}

function evaluateCondition(condition, defines) {
  const tokens = condition.match(/&&|\|\||==|!=|<=|>=|[()!<>]|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|[\w.-]+/g) ?? [];
  let cursor = 0;
  function expression() {
    let value = conjunct();
    while (tokens[cursor] === '||') {
      cursor++;
      const right = conjunct();
      value = value || right;
    }
    return value;
  }
  function conjunct() {
    let value = comparison();
    while (tokens[cursor] === '&&') {
      cursor++;
      const right = comparison();
      value = value && right;
    }
    return value;
  }
  function comparison() {
    const left = operand();
    const operator = tokens[cursor];
    if (!['==', '!=', '<', '>', '<=', '>='].includes(operator)) return left;
    cursor++;
    const right = operand();
    const numeric = /^\d+(?:\.\d+)*$/;
    const order = numeric.test(left) && numeric.test(right)
      ? compareNumbers(String(left), String(right)) : String(left ?? '').localeCompare(String(right ?? ''));
    return { '==': order === 0, '!=': order !== 0, '<': order < 0, '>': order > 0, '<=': order <= 0, '>=': order >= 0 }[operator];
  }
  function operand() {
    const value = tokens[cursor++];
    if (value === '!') return !operand();
    if (value === '(') {
      const result = expression();
      if (tokens[cursor++] !== ')') throw new Error('Malformed Haxe conditional: ' + condition);
      return result;
    }
    if (/^["']/.test(value)) return value.slice(1, -1);
    if (value === 'true' || value === 'false') return value === 'true';
    if (/^\d/.test(value)) return value;
    return defines[value] ?? defines[value?.replaceAll('-', '_')];
  }
  const result = expression();
  if (cursor !== tokens.length) throw new Error('Unsupported Haxe conditional: ' + condition);
  return Boolean(result);
}

function compareNumbers(left, right) {
  const a = left.split('.').map(Number);
  const b = right.split('.').map(Number);
  if (a.length <= 2 && b.length <= 2) return Number(left) - Number(right);
  for (let index = 0; index < Math.max(a.length, b.length); index++) {
    const difference = (a[index] ?? 0) - (b[index] ?? 0);
    if (difference) return difference;
  }
  return 0;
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
  let parametersClosed = false;
  let returnType = false;
  for (let index = low; index < tokens.length && tokens[index].start < end; index++) {
    const value = tokens[index].text;
    if (levels.length === 0) {
      const previous = header.at(-1);
      if (parametersClosed) {
        if (!returnType && value === ':') returnType = true;
        else if (!returnType || !continuesType(previous, value)) break;
      }
      if ([';', 'return', 'throw', 'switch'].includes(value)) break;
      if (value === '=' && !header.includes('typedef')) break;
      if (value === '{' && ![':', '->', '='].includes(previous)) break;
    }
    if (['(', '[', '<', '{'].includes(value)) levels.push(value);
    const opening = { ')': '(', ']': '[', '>': '<', '}': '{' }[value];
    if (opening && levels.at(-1) === opening) {
      levels.pop();
      if (value === ')' && !levels.length && !returnType && /^(?:\w+ )*function$/.test(header.slice(0, header.indexOf('function') + 1).join(' '))) {
        parametersClosed = true;
      }
    }
    header.push(value);
  }
  const signature = header.join(' ');
  // Haxe outline ranges start after annotations. Keep these in the recorded declaration.
  return before.length ? signature + ' [' + before.join(' ') + ']' : signature;
}

function continuesType(previous, value) {
  return [':', '.', '->', '?'].includes(previous) || ['.', '->', '<'].includes(value);
}

function add(surface, name, signature) {
  const signatures = surface[name] ??= [];
  if (!signatures.includes(signature)) signatures.push(signature);
}

function compare(profile, expected, actual, incomplete = false) {
  const reference = expected.declarations;
  const flight = actual.declarations;
  const internal = new Set([...(expected.secondaryTypes ?? []), ...(actual.secondaryTypes ?? [])]);
  for (const [name, signatures] of Object.entries(reference)) {
    if (signatures.every(isHidden)) internal.add(name);
  }
  for (const [name, signatures] of Object.entries(flight)) {
    if (!(name in reference) && (name.split('.').at(-1).startsWith('__') || signatures.every(isHidden))) internal.add(name);
  }

  function report(kind, name, detail) {
    const owner = name.slice(0, name.lastIndexOf('.'));
    const entry = `${kind} [${profile}] ${name}${detail}`;
    if (internal.has(name) || internal.has(owner)) advisory.push(entry + ' [internal]');
    else if (isAllowed(profile, name, kind, reference[name], flight[name])) {
      advisory.push(entry + ` [${allowList[name].reason}]`);
    } else if (kind === 'ADDED' && isOpenfl96Addition(profile, name, flight[name])) {
      advisory.push(entry + ` [OpenFL ${openfl96.version} ${openfl96.commit.slice(0, 7)} additive API]`);
    } else differences.push(entry);
  }

  for (const [name, signatures] of Object.entries(reference)) {
    if (!(name in flight)) report('MISSING', name, `: ${signatures.join(' | ')}`);
    else if (!incomplete && JSON.stringify(signatures) !== JSON.stringify(flight[name])) {
      const detail = `\n  OpenFL: ${signatures.join(' | ')}\n  Flight: ${flight[name].join(' | ')}`;
      if (JSON.stringify(comparable(signatures)) === JSON.stringify(comparable(flight[name]))) {
        advisory.push(`CHANGED [${profile}] ${name}${detail} [equivalent declaration]`);
      } else report('CHANGED', name, detail);
    } else if (incomplete && profile === 'npm Haxe externs' && signatureShapes(signatures).join('|') !== signatureShapes(flight[name]).join('|')) {
      report('CHANGED', name, `\n  OpenFL: ${signatures.join(' | ')}\n  Flight: ${flight[name].join(' | ')}`);
    }
  }
  for (const [name, signatures] of Object.entries(flight)) {
    if (!(name in reference) && !incomplete) {
      report('ADDED', name, `: ${signatures.join(' | ')}`);
    }
  }
}

function isOpenfl96Addition(profile, name, actual) {
  const declared = openfl96?.profiles?.[profile]?.declarations?.[name];
  return Boolean(declared) && JSON.stringify(comparable(declared)) === JSON.stringify(comparable(actual));
}

function isAllowed(profile, name, kind, expected, actual) {
  const exception = allowList[name];
  if (!exception) return false;
  if (profile.startsWith('npm ') && kind === 'MISSING' && exception.npmMissing) return true;
  if (!exception.kinds.includes(kind) || (exception.profiles && !exception.profiles.includes(profile))) return false;
  if (!exception.signatures) return true;
  return JSON.stringify(comparable(expected)) === JSON.stringify([exception.signatures.openfl])
    && JSON.stringify(comparable(actual)) === JSON.stringify([exception.signatures.flight]);
}

function isHidden(signature) {
  const metadata = signature.match(/ \[@:.*\]$/)?.[0] ?? '';
  return /@:noCompletion\b|@:dox \( hide \)/.test(metadata);
}

function comparable(signatures) {
  return [...new Set(signatures.map(signature => signature.replace(/^(\w+ (?:\w+ )*var \w+) \( default , default \)(?= :)/, '$1').replace(/ \[(@:.*)\]$/, (_, metadata) => {
    const publicMetadata = metadata.split(/ (?=@:)/).filter(annotation =>
      !/^@:(?:access|allow|fileXml|noDebug|autoBuild|keep)\b/.test(annotation));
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
    const namespace = ['openfl', ...path.relative(root, path.dirname(file)).split(path.sep).filter(Boolean)].join('.');
    source.forEachChild(visit);
    function visit(node) {
      if ([ts.SyntaxKind.ClassDeclaration, ts.SyntaxKind.InterfaceDeclaration, ts.SyntaxKind.EnumDeclaration].includes(node.kind)
          && node.name) {
        const owner = namespace + '.' + node.name.getText(source);
        add(surface, owner, node.name.getText(source));
        for (const member of node.members) {
          if (member.modifiers?.some(modifier => [ts.SyntaxKind.PrivateKeyword, ts.SyntaxKind.ProtectedKeyword].includes(modifier.kind))) continue;
          const name = member.name?.getText(source) ?? (ts.isConstructorDeclaration(member) ? 'new' : null);
          if (name && !name.startsWith('__')) add(surface, owner + '.' + name, member.getText(source).replace(/\s+/g, ' '));
        }
        return;
      }
      if ((ts.isFunctionDeclaration(node) || ts.isTypeAliasDeclaration(node)) && node.name) {
        add(surface, namespace + '.' + node.name.getText(source), node.getText(source).replace(/\s+/g, ' '));
      }
      node.forEachChild(visit);
    }
  }
  return surface;
}
