// Completes the Haxe externs the npm package ships. The published OpenFL 9.5.2 externs are kept, with
// their documentation, and reconciled with the OpenFL 9.5.2 JavaScript public API snapshot and the bundle:
// - a snapshot member the extern lacks is generated from its snapshot declaration, if the bundle has it;
// - a member whose parameters the published extern truncates is replaced by the snapshot's;
// - a public member neither the snapshot nor the bundle has is removed (the snapshot alone misses
//   members that macros or the openfljs build add, such as a shader's inputs);
// - a type the package ships as a JavaScript module but has no extern for is generated whole;
// - every inline constant takes the value openfl-flight compiles for the bundle (-D openfljs), so an
//   extern constant equals what the runtime compares against.
// A snapshot member the bundle lacks is an error: the bundle must ship the 9.5.2 public API.

const builtinTypes = new Set(['Any', 'Array', 'Bool', 'Class', 'Dynamic', 'Float', 'Int', 'Iterator', 'KeyValueIterator',
  'Map', 'Null', 'String', 'UInt', 'Void', 'Date', 'EReg', 'Math', 'Std', 'Type', 'Xml', 'Enum', 'EnumValue',
  'T', 'K', 'V']);

// A member as the snapshot declares it, rewritten in the extern conventions the published files use.
export function externDeclaration(snapshotDeclaration) {
  let text = snapshotDeclaration.replace(/\s*\[@[^\]]*\]\s*$/u, '');
  text = text.replace(/\boverride\s+/u, 'override ');
  const property = text.match(/^(.*\bvar\s+\w+)\s*\(\s*(\w+)\s*,\s*(\w+)\s*\)(.*)$/u);
  if (property) {
    const [, head, read, write, tail] = property;
    const writable = !['never', 'null'].includes(write);
    text = writable ? `${head}${tail}` : `${head}(default, null)${tail}`;
    if (read === 'null') text = `${head}${tail}`;
  }
  return compact(text) + ';';
}

// Joins the snapshot's spaced tokens back into ordinary Haxe.
function compact(text) {
  return text
    .replace(/\s*([(),:<>=?])\s*/gu, '$1')
    .replace(/,/gu, ', ')
    .replace(/:/gu, ':')
    .replace(/=/gu, ' = ')
    .replace(/\)\s*:/gu, '):')
    .replace(/(\w)\(/gu, '$1(')
    .replace(/\s+/gu, ' ')
    .replace(/= - (\d)/gu, '= -$1')
    .replace(/\(\. \. \. /gu, '(...')
    .trim();
}

function isTypeDeclaration(declaration) {
  return /\b(?:class|interface|abstract|enum|typedef)\b/u.test(declaration.split('[')[0]) && !/\b(?:var|function)\b/u.test(declaration);
}

// An inline function needs a body, so it cannot be an extern member: it belongs to an abstract.
function isInlineFunction(declaration) {
  return /\binline\b[^(]*\bfunction\b/u.test(declaration);
}

export function memberName(declaration) {
  return declaration.match(/\b(?:var|function|final)\s+(\w+)/u)?.[1];
}

function parameterNames(declaration) {
  const open = declaration.indexOf('(');
  if (open < 0 || !/\bfunction\b/u.test(declaration)) return null;
  let depth = 0;
  let end = open;
  for (; end < declaration.length; end++) {
    if (declaration[end] === '(') depth++;
    else if (declaration[end] === ')' && --depth === 0) break;
  }
  const inner = declaration.slice(open + 1, end);
  const names = [];
  depth = 0;
  let current = '';
  for (const character of inner) {
    if ('<({['.includes(character)) depth++;
    if ('>)}]'.includes(character)) depth--;
    if (character === ',' && depth === 0) { names.push(current); current = ''; } else current += character;
  }
  if (current.trim()) names.push(current);
  return names.map(parameter => parameter.trim().replace(/^\?/u, '').split(/[\s:=]/u)[0]).filter(Boolean);
}

// Tracks `#if flash` regions line by line, including their `#else` branches, which do compile on js.
function flashTracker() {
  const stack = [];
  return line => {
    const trimmed = line.trim();
    if (/^#if\b/u.test(trimmed)) {
      stack.push({ flash: /^#if\s*\(?\s*!?\s*flash\b(?!\s*\|\|)/u.test(trimmed) && !/^#if\s*\(?\s*!\s*flash\b/u.test(trimmed), negated: /^#if\s*\(?\s*!\s*flash\b/u.test(trimmed), branch: 0 });
    } else if (/^#(?:else|elseif)\b/u.test(trimmed) && stack.length) {
      const top = stack.at(-1);
      top.branch++;
      if (top.flash) top.flash = false;
      else if (top.negated && /^#else\b/u.test(trimmed)) top.flash = true;
    } else if (/^#end\b/u.test(trimmed)) {
      stack.pop();
    }
    return stack.some(entry => entry.flash);
  };
}

// The extern class body: its brace span, and every member declared at its top level outside `#if flash`.
export function parseExtern(source) {
  const header = source.match(/^[ \t]*(?:@[\w:.]+(?:\([^)\n]*\))?\s+)*extern\s+(?:class|interface)\s+(\w+)[^{]*\{/mu);
  if (!header) return null;
  const bodyStart = header.index + header[0].length;
  let depth = 1;
  let index = bodyStart;
  const members = [];
  let statementStart = bodyStart;
  const inFlash = flashTracker();
  let flashDepth = 0;
  while (index < source.length && depth > 0) {
    const lineStart = source.lastIndexOf('\n', index - 1) + 1;
    if (index === lineStart) {
      const end = source.indexOf('\n', lineStart);
      flashDepth = inFlash(source.slice(lineStart, end < 0 ? source.length : end)) ? 1 : 0;
    }
    const character = source[index];
    if (source.startsWith('/*', index)) {
      index = source.indexOf('*/', index) + 2;
      if (depth === 1) statementStart = index;
      continue;
    }
    if (source.startsWith('//', index)) {
      index = source.indexOf('\n', index);
      if (depth === 1) statementStart = index;
      continue;
    }
    if (character === '"') {
      index = source.indexOf('"', index + 1) + 1;
      continue;
    }
    if (character === '{') depth++;
    if (character === '}') {
      depth--;
      if (depth === 0) break;
    }
    // A member ends at `;`, or at the `}` closing a function body that brings the class back to depth 1.
    if ((character === ';' && depth === 1) || (character === '}' && depth === 1 && /\bfunction\b/u.test(source.slice(statementStart, index)))) {
      const raw = source.slice(statementStart, index + 1);
      const leading = raw.length - raw.trimStart().length;
      const start = statementStart + leading;
      let text = source.slice(start, index + 1);
      // Preprocessor lines between members belong to neither neighbour.
      const preprocessor = text.match(/^(?:#[^\n]*\n\s*)+/u);
      const offset = preprocessor ? preprocessor[0].length : 0;
      text = text.slice(offset);
      const name = memberName(text);
      if (name && !flashDepth) {
        const isPublic = /^(?:@[\w:.]+(?:\([^)]*\))?\s+)*(?:(?:static|override|dynamic|inline|extern|macro)\s+)*public\b/u.test(text)
          || /\bpublic\s+(?:static\s+|override\s+|inline\s+)*(?:var|function|final)\b/u.test(text);
        members.push({ name, text, start: start + offset, end: index + 1, isPublic, isStatic: /\bstatic\b/u.test(text) });
      }
      statementStart = index + 1;
    }
    index++;
  }
  return { name: header[1], bodyStart, bodyEnd: index, members };
}

// The fully qualified supertypes of a snapshot type, nearest first.
export function supertypes(typeName, declarations) {
  const chain = [];
  let current = typeName;
  while (current) {
    const header = declarations[current]?.[0]?.split('[')[0] ?? '';
    const parent = header.match(/\bextends\s+([\w.]+)/u)?.[1];
    const interfaces = [...header.matchAll(/\bimplements\s+([\w.]+)/gu)].map(match => match[1]);
    const resolve = name => resolveType(name, current, declarations);
    for (const name of interfaces) {
      const resolved = resolve(name);
      if (resolved) chain.push(resolved);
    }
    current = parent ? resolve(parent) : null;
    if (current) chain.push(current);
  }
  return chain;
}

// A simple or qualified type name, as written in `owner`'s module, resolved against the snapshot's types.
export function resolveType(name, owner, declarations) {
  const plain = name.replace(/\s+/gu, '').replace(/<.*$/u, '');
  if (declarations[plain]) return plain;
  const ownerPackage = owner.split('.').slice(0, -1).join('.');
  if (declarations[`${ownerPackage}.${plain}`]) return `${ownerPackage}.${plain}`;
  const candidates = Object.keys(declarations).filter(key => key.endsWith('.' + plain) && /^\w*\s*(?:class|interface|abstract|enum|typedef)\b|^(?:extern |final |@)/u.test(declarations[key][0])
    && !key.slice(0, -plain.length - 1).split('.').some(part => /^[A-Z]/u.test(part)));
  return candidates.length === 1 ? candidates[0] : null;
}

// The number of supertypes a type names, resolved or not: fewer resolved ones means a supertype lies outside
// the snapshot (such as haxe.Exception), whose members the snapshot cannot list.
function superclassCount(typeName, declarations) {
  let count = 0;
  let current = typeName;
  while (current) {
    const header = declarations[current]?.[0]?.split('[')[0] ?? '';
    count += [...header.matchAll(/\bimplements\s+[\w.]+/gu)].length;
    const parent = header.match(/\bextends\s+([\w.]+)/u)?.[1];
    if (!parent) break;
    count++;
    current = resolveType(parent, current, declarations);
  }
  return count;
}

// Compares one extern with the snapshot entries of its type.
export function reconcile(typeName, source, declarations) {
  const parsed = parseExtern(source);
  if (!parsed) return null;
  const expected = new Map();
  for (const [key, values] of Object.entries(declarations)) {
    if (!key.startsWith(typeName + '.')) continue;
    const member = key.slice(typeName.length + 1);
    if (member.includes('.')) continue;
    if (isTypeDeclaration(values[0])) continue;
    expected.set(member, values[0]);
  }
  const present = new Map(parsed.members.filter(member => member.isPublic).map(member => [member.name, member]));
  // A published private declaration (such as InteractiveObject's constructor) is deliberate: keep it.
  const declared = new Set(parsed.members.map(member => member.name));
  const added = [];
  const replaced = [];
  const removed = [];
  const skipped = [];
  for (const [name, declaration] of expected) {
    if (isInlineFunction(declaration)) {
      if (!present.has(name)) skipped.push({ name, declaration, reason: 'inline helper' });
      continue;
    }
    const member = present.get(name);
    if (!member) {
      if (!declared.has(name)) added.push({ name, declaration: externDeclaration(declaration) });
      continue;
    }
    const want = parameterNames(declaration);
    const have = parameterNames(member.text);
    if (want && have && !member.text.includes('#') && want.join(',') !== have.join(',') && want.length > have.length
        && have.every((parameter, index) => parameter === want[index])) {
      replaced.push({ name, member, declaration: externDeclaration(declaration) });
    }
  }
  const inherited = new Set(supertypes(typeName, declarations).flatMap(type => Object.keys(declarations)
    .filter(key => key.startsWith(type + '.') && !key.slice(type.length + 1).includes('.'))
    .map(key => key.slice(type.length + 1))));
  const outside = supertypes(typeName, declarations).length < superclassCount(typeName, declarations);
  for (const [name, member] of present) {
    // A member with a body (a published inline helper) is self-contained: it needs nothing from the bundle.
    if (!expected.has(name) && !inherited.has(name) && name !== 'new' && !member.text.includes('{')) removed.push({ name, member, outside });
  }
  return { parsed, added, replaced, removed, skipped };
}

// --- Bundle surface ---------------------------------------------------------------------------------

// Whether the bundle exposes a member: 'yes', 'no', or 'unknown' for an instance field of a class that
// cannot be constructed without arguments.
export function bundleHas(openfl, typeName, name, isStatic) {
  const parts = typeName.split('.').slice(1);
  const type = parts.reduce((object, part) => object?.[part], openfl) ?? openfl[parts.at(-1)];
  if (!type) return 'no-type';
  if (name === 'new') return 'yes';
  if (isStatic) return name in type ? 'yes' : 'no';
  for (let prototype = type.prototype; prototype; prototype = Object.getPrototypeOf(prototype)) {
    if (Object.getOwnPropertyDescriptor(prototype, name)) return 'yes';
  }
  try {
    return name in new type() ? 'yes' : 'no';
  } catch {
    return 'unknown';
  }
}

export function bundleStatic(openfl, typeName, name) {
  const parts = typeName.split('.').slice(1);
  const type = parts.reduce((object, part) => object?.[part], openfl) ?? openfl[parts.at(-1)];
  const value = type?.[name];
  return ['string', 'number', 'boolean'].includes(typeof value) ? value : undefined;
}

// --- Constants --------------------------------------------------------------------------------------

// Each top-level constant of an extern or extern abstract, outside `#if flash`: `var NAME = value;`.
export function constants(source) {
  const found = [];
  const inFlash = flashTracker();
  let comment = false;
  let offset = 0;
  for (const line of source.split('\n')) {
    const trimmed = line.trim();
    const wasComment = comment;
    // Code samples in documentation comments are not declarations.
    if (comment) comment = !line.includes('*/');
    else if (line.includes('/*') && !line.slice(line.indexOf('/*')).includes('*/')) comment = true;
    const flash = inFlash(line);
    if (!wasComment && !line.trimStart().startsWith('/*') && !trimmed.startsWith('#') && !flash) {
      const match = line.match(/^(\s*(?:@[\w:.]+(?:\([^)]*\))?\s+)*public\s+(?:static\s+)?(?:inline\s+)?var\s+(\w+)(?:\s*:\s*[^=;]+?)?\s*=\s*)([^;]+?)(\s*;.*)$/u);
      if (match) found.push({ name: match[2], value: match[3], start: offset, end: offset + line.length, line, prefix: match[1], suffix: match[4] });
    }
    offset += line.length + 1;
  }
  return found;
}

// The probe expression for every constant in the externs, so the build can read their openfljs values.
export function constantNames(externs) {
  const names = [];
  for (const [filename, source] of externs) {
    const type = typeOf(filename);
    for (const constant of constants(source)) names.push(`${type}.${constant.name}`);
  }
  return names;
}

// A Haxe compile-time probe: it types each named constant as the bundle compiles it, reads the literal its
// inline value reduces to, and writes the values as JSON. A name that openfl-flight does not define, or
// that is not a compile-time constant, is left out. Its build passes -D const_probe_names=<names file>
// and -D const_probe_out=<result file>, with --no-output.
export const constantProbeSource = `class ConstProbe {
\tstatic function main():Void {
\t\tvalues();
\t}

\tmacro static function values():haxe.macro.Expr {
\t\tfinal names:Array<String> = haxe.Json.parse(sys.io.File.getContent(haxe.macro.Context.definedValue("const_probe_names")));
\t\tfinal result = new haxe.DynamicAccess<Dynamic>();
\t\tfor (name in names) {
\t\t\tfinal typed = try haxe.macro.Context.typeExpr(haxe.macro.Context.parse(name, haxe.macro.Context.currentPos())) catch (_:Dynamic) null;
\t\t\tfinal value = typed == null ? null : constant(typed);
\t\t\tif (value != null) result.set(name, value);
\t\t}
\t\tsys.io.File.saveContent(haxe.macro.Context.definedValue("const_probe_out"), haxe.Json.stringify(result));
\t\treturn macro null;
\t}

\t#if macro
\tstatic function constant(expr:haxe.macro.Type.TypedExpr):Dynamic {
\t\treturn switch (expr.expr) {
\t\t\tcase TConst(TString(value)): value;
\t\t\tcase TConst(TInt(value)): value;
\t\t\tcase TConst(TFloat(value)): Std.parseFloat(value);
\t\t\tcase TConst(TBool(value)): value;
\t\t\tcase TUnop(OpNeg, false, inner): switch (constant(inner)) { case null: null; case value: -value; };
\t\t\tcase TCast(inner, _) | TParenthesis(inner) | TMeta(_, inner): constant(inner);
\t\t\tdefault: null;
\t\t}
\t}
\t#end
}
`;

function literal(value) {
  return typeof value === 'string' ? JSON.stringify(value) : String(value);
}

function typeOf(filename) {
  return filename.replace(/^lib\//u, '').replace(/\.hx$/u, '').replaceAll('/', '.');
}

// --- Imports ----------------------------------------------------------------------------------------

const standardTypes = new Map([
  ['Int64', 'haxe.Int64'], ['Bytes', 'haxe.io.Bytes'], ['BytesData', 'haxe.io.BytesData'],
  ['ArrayBuffer', 'js.lib.ArrayBuffer'], ['ArrayBufferView', 'js.lib.ArrayBufferView'],
  ['Uint8Array', 'js.lib.Uint8Array'], ['Float32Array', 'js.lib.Float32Array'], ['Int16Array', 'js.lib.Int16Array'],
  ['Element', 'js.html.Element'], ['PosInfos', 'haxe.PosInfos'], ['Promise', 'js.lib.Promise'], ['Function', 'haxe.Constraints.Function'],
]);

function addImports(source, typeName, declarations, texts, errors) {
  const ownPackage = typeName.split('.').slice(0, -1).join('.');
  const imported = new Set([...source.matchAll(/^\s*import\s+([\w.]+)\s*;/gmu)].map(match => match[1].split('.').at(-1)));
  const declared = new Set([...source.matchAll(/\b(?:class|interface|abstract|typedef|enum)\s+(\w+)/gu)].map(match => match[1]));
  const needed = new Map();
  for (const text of texts) {
    const parameters = new Set([...text.matchAll(/<\s*([A-Z]\w*)(?:\s*,\s*([A-Z]\w*))*\s*>\s*\(/gu)].flatMap(match => match.slice(1).filter(Boolean)));
    for (const [, name] of text.matchAll(/(?<![\w.])([A-Z]\w*)\b/gu)) {
      if (builtinTypes.has(name) || parameters.has(name) || imported.has(name) || declared.has(name) || needed.has(name)) continue;
      if (/^[A-Z0-9_]+$/u.test(name) && name.length > 1) continue;
      if (declarations[`${ownPackage}.${name}`]) continue;
      const resolved = standardTypes.get(name) ?? resolveType(name, typeName, declarations);
      if (resolved) needed.set(name, resolved);
      else errors.push(`${typeName}: cannot resolve type ${name} for a generated member`);
    }
  }
  if (!needed.size) return source;
  const lines = [...needed.values()].sort().map(type => `import ${type};`).join('\n') + '\n';
  const lastImport = [...source.matchAll(/^\s*import\s+[\w.]+\s*;[^\n]*\n/gmu)].at(-1);
  if (lastImport) return source.slice(0, lastImport.index + lastImport[0].length) + lines + source.slice(lastImport.index + lastImport[0].length);
  const packageLine = source.match(/^package[^;]*;[^\n]*\n/mu);
  const at = packageLine ? packageLine.index + packageLine[0].length : 0;
  return source.slice(0, at) + '\n' + lines + source.slice(at);
}

// --- Generated types --------------------------------------------------------------------------------

function generatedExtern(typeName, declarations, values, errors) {
  const header = declarations[typeName][0].split('[')[0].trim().replace(/\s+/gu, ' ');
  const name = typeName.split('.').at(-1);
  const packageName = typeName.split('.').slice(0, -1).join('.');
  const members = Object.entries(declarations)
    .filter(([key, list]) => key.startsWith(typeName + '.') && !key.slice(typeName.length + 1).includes('.')
      && !isTypeDeclaration(list[0]))
    .map(([key, list]) => [key.slice(typeName.length + 1), list[0]])
    // A member naming a Lime type is left out, as stock's externs leave out Lime's types
    .filter(([, declaration]) => !unresolvedTypes(declaration, typeName, declarations).length);
  const module = typeName.replaceAll('.', '/');
  let body;
  if (/^(?:enum )?abstract\b/u.test(header)) {
    const entries = members.map(([member]) => [member, values.get(`${typeName}.${member}`)]).filter(([, value]) => value !== undefined);
    if (!entries.length) {
      errors.push(`${typeName}: no openfljs constant values for a generated enum`);
      return null;
    }
    const base = entries.every(([, value]) => typeof value === 'string') ? 'String' : 'Int';
    body = `#if (haxe_ver >= 4.0) enum #else @:enum #end abstract ${name}(${base}) from ${base} to ${base}\n{\n`
      + entries.map(([member, value]) => `\tpublic var ${member} = ${literal(value)};\n`).join('') + '}\n';
  } else if (/^(?:class|interface)\b/u.test(header)) {
    const kind = header.startsWith('interface') ? 'interface' : 'class';
    const declarationsText = members
      .filter(([, declaration]) => !isInlineFunction(declaration))
      .map(([member, declaration]) => withConstantValue(externDeclaration(declaration), `${typeName}.${member}`, values, null, typeName, member))
      .filter(Boolean)
      .map(declaration => `\t${declaration}\n`);
    // A supertype outside this package's Lime-free API (such as lime.ui.Window) is not part of the extern.
    const resolvedHeader = header.replace(/\s+extends\s+([\w. ]+?)(?=\s+implements\b|$)/u, (match, parent) =>
      resolveType(parent.replace(/\s+/gu, ''), typeName, declarations) ? match.replace(/\s+/gu, ' ') : '');
    const text = /\bextends\b/u.test(resolvedHeader) ? declarationsText : declarationsText.map(line => line.replace(/\boverride\s+/u, ''));
    body = `@:jsRequire("${module}", "default")\nextern ${resolvedHeader.replace(/^(?:class|interface)\s+\w+/u, `${kind} ${name}`)}\n{\n${text.join('')}}\n`;
  } else {
    errors.push(`${typeName}: no extern generator for "${header}"`);
    return null;
  }
  const source = `package ${packageName};\n\n// Generated from the OpenFL 9.5.2 public API snapshot: the published package has no extern for this module.\n${body}`;
  return addImports(source, typeName, declarations, [body], errors);
}

// The snapshot interfaces and enum abstracts that some extern names (by simple name in its package or by import) but no extern declares.
function referencedInterfaces(externs, declarations) {
  const found = new Set();
  for (const [filename, source] of externs) {
    const typeName = typeOf(filename);
    const ownPackage = typeName.split('.').slice(0, -1).join('.');
    for (const [, name] of source.replace(/\/\*[\s\S]*?\*\//gu, '').matchAll(/(?<![\w.])([A-Z]\w*)\b/gu)) {
      for (const candidate of [`${ownPackage}.${name}`, ...[...source.matchAll(new RegExp(`import\\s+([\\w.]+\\.${name})\\s*;`, 'gu'))].map(match => match[1])]) {
        if (/^(?:interface|(?:enum )?abstract)\b/u.test(declarations[candidate]?.[0] ?? '') && !externs.has(`lib/${candidate.replaceAll('.', '/')}.hx`)) found.add(candidate);
      }
    }
  }
  return found;
}

// The snapshot classes a declaration names that have neither an extern nor a JavaScript module. Interfaces
// and enum abstracts are generated on demand, so they always count as expressible.
// Type names in a declaration that the OpenFL snapshot does not declare: Lime's types (WindowAttributes, an imported
// LimeAssetLibrary), which the npm package's Haxe externs cannot name, as stock's own externs leave them out.
function unresolvedTypes(declaration, typeName, declarations) {
  const ownPackage = typeName.split('.').slice(0, -1).join('.');
  const parameters = new Set([...declaration.matchAll(/<\s*([A-Z]\w*)(?:\s*,\s*([A-Z]\w*))*\s*>\s*\(/gu)].flatMap(match => match.slice(1).filter(Boolean)));
  const qualifiedLime = [...declaration.matchAll(/\blime(?:\s*\.\s*\w+)+/gu)].map(match => match[0].replace(/\s+/gu, ''));
  return [...new Set([...qualifiedLime, ...[...declaration.matchAll(/(?<![\w.])([A-Z]\w*)\b/gu)].map(match => match[1])])].filter(name => name.startsWith('lime.') ||
    !builtinTypes.has(name) && !standardTypes.has(name) && !parameters.has(name) && name.length > 1 && !/^[A-Z0-9_]+$/u.test(name)
    && !declarations[`${ownPackage}.${name}`] && !resolveType(name, typeName, declarations));
}

function inexpressibleTypes(declaration, typeName, declarations, externs, modules) {
  const missing = [...unresolvedTypes(declaration, typeName, declarations)];
  for (const [, name] of declaration.matchAll(/(?<![\w.])([A-Z]\w*)\b/gu)) {
    if (builtinTypes.has(name) || standardTypes.has(name) || (/^[A-Z0-9_]+$/u.test(name) && name.length > 1)) continue;
    const resolved = resolveType(name, typeName, declarations);
    if (!resolved || /^(?:interface|(?:enum )?abstract)\b/u.test(declarations[resolved]?.[0] ?? '')) continue;
    if (externs.has(`lib/${resolved.replaceAll('.', '/')}.hx`) || [...modules].includes(resolved)) continue;
    if (!missing.includes(resolved)) missing.push(resolved);
  }
  return missing;
}

// The snapshot does not record initializers, so an inline constant takes its openfljs value (or the bundle's).
function withConstantValue(declaration, key, values, openfl, typeName, name) {
  if (!/\binline\s+var\b/u.test(declaration) || /=/u.test(declaration)) return declaration;
  const value = values.has(key) ? values.get(key) : openfl ? bundleStatic(openfl, typeName, name) : undefined;
  if (value === undefined) return null;
  return declaration.replace(/;$/u, ` = ${literal(value)};`);
}

// --- Completion -------------------------------------------------------------------------------------

// `externs` maps package paths (lib/openfl/…/Name.hx) to published sources. `modules` lists the types the
// package ships as JavaScript modules; `values` maps constant names to their openfljs values.
export function completeExterns({ externs, declarations, secondaryTypes = [], openfl, modules, values, handled = new Set() }) {
  const output = new Map(externs);
  const errors = [];
  const report = { added: [], replaced: [], removed: [], kept: [], constants: [], generated: [], unshipped: [], inexpressible: [] };
  const moduleSet = new Set(modules);
  for (const [filename, original] of externs) {
    const typeName = typeOf(filename);
    if (handled.has(typeName)) continue;
    let source = original;
    // A published extern for a type the bundle does not ship (no module, no namespace entry) stays as published.
    const shipped = bundleHas(openfl, typeName, 'new', false) !== 'no-type';
    if (!shipped && parseExtern(source)) report.unshipped.push(typeName);
    const result = shipped ? reconcile(typeName, source, declarations) : null;
    if (result) {
      const edits = [];
      for (const { name, member, declaration } of result.replaced) {
        edits.push({ start: member.start, end: member.end, text: declaration });
        report.replaced.push(`${typeName}.${name}`);
      }
      for (const { name, member, outside } of result.removed) {
        const isConstant = /\binline\s+var\b|^\s*public\s+var\s+[A-Z0-9_]+\s*=/u.test(member.text);
        const present = isConstant ? 'no' : bundleHas(openfl, typeName, name, member.isStatic);
        if (present === 'no' && !outside) {
          const before = source.slice(0, member.start);
          const doc = before.match(/\/\*\*(?:(?!\*\/)[\s\S])*\*\/\s*$/u);
          edits.push({ start: doc ? doc.index : member.start, end: member.end, text: '' });
          report.removed.push(`${typeName}.${name}`);
        } else {
          report.kept.push(`${typeName}.${name} (${outside ? 'inherited from outside the snapshot' : `bundle: ${present}`})`);
        }
      }
      const added = [];
      for (const { name, declaration: generated } of result.added) {
        const declaration = withConstantValue(generated, `${typeName}.${name}`, values, openfl, typeName, name);
        if (!declaration) {
          report.inexpressible.push(`${typeName}.${name} (an inline constant with no openfljs or bundle value)`);
          continue;
        }
        const missing = inexpressibleTypes(declaration, typeName, declarations, externs, modules);
        if (missing.length) {
          report.inexpressible.push(`${typeName}.${name} (names ${missing.join(', ')}, which the package ships no module or extern for)`);
          continue;
        }
        const present = bundleHas(openfl, typeName, name, /\bstatic\b/u.test(declaration));
        if (present === 'no' || present === 'no-type') {
          errors.push(`${typeName}.${name} is OpenFL 9.5.2 public API but the bundle lacks it (${present})`);
          continue;
        }
        // A published extern whose Lime parent is commented out (/*extends LimeAssetLibrary*/) has no parent to override
        const hasParent = /\bextern\s+class\s+\w+[^{]*\bextends\b/u.test(source.replace(/\/\*[\s\S]*?\*\//gu, ''));
        added.push(hasParent ? declaration : declaration.replace(/\boverride\s+/u, ''));
        report.added.push(`${typeName}.${name}`);
      }
      edits.sort((left, right) => right.start - left.start);
      for (const edit of edits) source = source.slice(0, edit.start) + edit.text + source.slice(edit.end);
      if (added.length) {
        const parsed = parseExtern(source);
        const insertion = parsed.bodyEnd;
        const lineStart = source.lastIndexOf('\n', insertion - 1) + 1;
        const block = added.map(declaration => `\t${declaration}\n`).join('');
        source = source.slice(0, lineStart) + '\n\t// Generated from the OpenFL 9.5.2 public API snapshot.\n' + block + source.slice(lineStart);
      }
      const introduced = [...added, ...result.replaced.map(({ declaration }) => declaration)];
      if (introduced.length) source = addImports(source, typeName, declarations, introduced, errors);
    }
    for (const constant of constants(source).reverse()) {
      const key = `${typeName}.${constant.name}`;
      // A static the openfljs build does not inline is read from the bundle itself.
      const runtimeValue = bundleStatic(openfl, typeName, constant.name);
      if (!values.has(key) && runtimeValue !== undefined && declarations[key]) values.set(key, runtimeValue);
      if (!values.has(key)) {
        if (!declarations[key]) {
          const before = source.slice(0, constant.start);
          const doc = before.match(/\/\*\*(?:(?!\*\/)[\s\S])*\*\/\s*$/u);
          const start = doc ? doc.index : constant.start;
          source = source.slice(0, start) + source.slice(constant.end + 1);
          report.removed.push(key);
        } else {
          errors.push(`${key} is OpenFL 9.5.2 public API but has no openfljs value`);
        }
        continue;
      }
      const value = literal(values.get(key));
      if (value !== constant.value.trim() && JSON.stringify(values.get(key)) !== constant.value.trim()
          && Number(constant.value) !== values.get(key)) {
        source = source.slice(0, constant.start) + constant.prefix + value + constant.suffix + source.slice(constant.end);
        report.constants.push(`${key}: ${constant.value.trim()} -> ${value}`);
      }
    }
    output.set(filename, source);
  }
  const secondary = new Set(secondaryTypes);
  // Interfaces and enum abstracts have no JavaScript module, but a generated member may name one: give it an extern too.
  for (let pass = 0; pass < 3; pass++) {
    for (const typeName of referencedInterfaces(output, declarations)) {
      const filename = `lib/${typeName.replaceAll('.', '/')}.hx`;
      if (output.has(filename) || secondary.has(typeName)) continue;
      const source = generatedExtern(typeName, declarations, values, errors);
      if (source) {
        output.set(filename, source.replace(/@:jsRequire\([^)]*\)\n/u, ''));
        report.generated.push(typeName);
      }
    }
  }
  for (const typeName of modules) {
    const filename = `lib/${typeName.replaceAll('.', '/')}.hx`;
    if (output.has(filename) || secondary.has(typeName) || !declarations[typeName]) continue;
    const source = generatedExtern(typeName, declarations, values, errors);
    if (source) {
      output.set(filename, source);
      report.generated.push(typeName);
    }
  }
  return { externs: output, report, errors };
}

// --- ByteArray --------------------------------------------------------------------------------------

// OpenFL 9.5.2's ByteArray is an abstract over ByteArrayData, which gives it array access and its
// conversions. The bundle's ByteArray module exports the ByteArrayData class, so the published extern
// class becomes ByteArrayData and the module gains that abstract, with the same members and conversions.
export function byteArrayModule(published, openfl) {
  const header = 'extern class ByteArray implements';
  if (published.split(header).length !== 2) throw new Error('The published ByteArray extern changed shape');
  let source = published.replace(header, 'extern class ByteArrayData implements');
  const prototype = new openfl.ByteArray(0);
  for (const name of ['readInt64', 'writeInt64', 'getData']) {
    if (typeof prototype[name] !== 'function') throw new Error(`The bundle's ByteArray lacks ${name}`);
  }
  for (const name of ['fromArrayBuffer', 'fromBytes', 'loadFromBytes', 'loadFromFile']) {
    if (typeof openfl.ByteArray[name] !== 'function') throw new Error(`The bundle's ByteArray lacks static ${name}`);
  }
  const parsed = parseExtern(source);
  const lineStart = source.lastIndexOf('\n', parsed.bodyEnd - 1) + 1;
  source = source.slice(0, lineStart) + `
\tpublic function readInt64():Int64;
\tpublic function writeInt64(value:Int64):Void;
\t@:noCompletion public function getData():ArrayBuffer;
` + source.slice(lineStart);
  source = source.replace('import haxe.io.Bytes;\n', 'import haxe.Int64;\nimport haxe.io.Bytes;\nimport haxe.io.BytesData;\n');
  return source.trimEnd() + `

/**
\tThe OpenFL 9.5.2 ByteArray abstract over ByteArrayData: the same members, with array access
\t(\`bytes[0]\`) and conversions from ArrayBuffer, Bytes and BytesData.
**/
@:forward
@:transitive
abstract ByteArray(ByteArrayData) from ByteArrayData to ByteArrayData
{
\tpublic static var defaultEndian(get, set):Endian;
\tpublic static var defaultObjectEncoding(get, set):ObjectEncoding;

\tpublic inline function new(length:Int = 0)
\t{
\t\tthis = new ByteArrayData(length);
\t}

\t@:from public static inline function fromArrayBuffer(buffer:ArrayBuffer):ByteArray
\t{
\t\treturn ByteArrayData.fromArrayBuffer(buffer);
\t}

\t@:from public static inline function fromBytes(bytes:Bytes):ByteArray
\t{
\t\treturn ByteArrayData.fromBytes(bytes);
\t}

\t@:from @:noCompletion public static inline function fromBytesData(bytesData:BytesData):ByteArray
\t{
\t\treturn bytesData == null ? null : ByteArrayData.fromBytes(Bytes.ofData(bytesData));
\t}

\t/**
\t\tHTML5 does not support loading files synchronously, so this always returns \`null\`.
\t\tUse \`loadFromFile\` to load a file asynchronously.
\t**/
\tpublic static inline function fromFile(path:String):ByteArray
\t{
\t\treturn null;
\t}

\tpublic static inline function loadFromBytes(bytes:Bytes):Future<ByteArray>
\t{
\t\treturn cast ByteArrayData.loadFromBytes(bytes);
\t}

\tpublic static inline function loadFromFile(path:String):Future<ByteArray>
\t{
\t\treturn cast ByteArrayData.loadFromFile(path);
\t}

\t@:arrayAccess @:noCompletion private inline function get(index:Int):Int
\t{
\t\treturn this.get(index);
\t}

\t@:arrayAccess @:noCompletion private inline function set(index:Int, value:Int):Int
\t{
\t\treturn this.set(index, value);
\t}

\t@:to @:noCompletion public static inline function toArrayBuffer(byteArray:ByteArray):ArrayBuffer
\t{
\t\treturn (byteArray : ByteArrayData).getData();
\t}

\t@:noCompletion private static inline function get_defaultEndian():Endian
\t{
\t\treturn ByteArrayData.defaultEndian;
\t}

\t@:noCompletion private static inline function set_defaultEndian(value:Endian):Endian
\t{
\t\treturn ByteArrayData.defaultEndian = value;
\t}

\t@:noCompletion private static inline function get_defaultObjectEncoding():ObjectEncoding
\t{
\t\treturn ByteArrayData.defaultObjectEncoding;
\t}

\t@:noCompletion private static inline function set_defaultObjectEncoding(value:ObjectEncoding):ObjectEncoding
\t{
\t\treturn ByteArrayData.defaultObjectEncoding = value;
\t}
}
`;
}

// --- Vector -----------------------------------------------------------------------------------------

// OpenFL 9.5.2's Vector overloads push and unshift with rest arguments and has an inline ofValues. The
// published abstract forwards a single value, although the bundle's methods take any number. On Haxe 4.2
// and later (rest arguments and overloads), the abstract gets 9.5.2's signatures; the published bodies,
// with their fixed-length checks, stay for older compilers.
export function vectorModule(published) {
  const push = `\tpublic /*inline*/ function push(x:T):Int
\t{
\t\t// return this.push (x);
\t\tif (!fixed)
\t\t{
\t\t\treturn untyped #if haxe4 js.Syntax.code #else __js__ #end ("Array.prototype.push.call")(this, x);
\t\t}
\t\telse
\t\t{
\t\t\treturn untyped #if haxe4 js.Syntax.code #else __js__ #end ("this").length;
\t\t}
\t}
`;
  const unshift = `\tpublic /*inline*/ function unshift(x:T):Void
\t{
\t\t// this.unshift (x);
\t\tif (!this.fixed)
\t\t{
\t\t\tuntyped #if haxe4 js.Syntax.code #else __js__ #end ("Array.prototype.unshift.call")(this, x);
\t\t}
\t}
`;
  for (const [name, text] of [['push', push], ['unshift', unshift]]) {
    if (published.split(text).length !== 2) throw new Error(`The published Vector ${name} changed shape`);
  }
  // Flash throws RangeError #1126 and keeps the length when a fixed vector's length is set. A JavaScript
  // array's length cannot be intercepted, so this holds for Haxe code; JavaScript callers set it directly.
  const setLength = '\t@:noCompletion private inline function set_length(value:Int):Int\n\t{\n\t\treturn this.length = value;\n\t}\n';
  if (published.split(setLength).length !== 2) throw new Error('The published Vector length setter changed shape');
  published = published.replace(setLength, `\t@:noCompletion private inline function set_length(value:Int):Int
\t{
\t\tif (this.fixed && value != this.length) throw new openfl.errors.RangeError("Error #1126: Cannot change the length of a fixed Vector.");
\t\tfinal current = this.length;
\t\tthis.length = value;
\t\tfinal elementDefault:Dynamic = untyped this.__default;
\t\tif (elementDefault != null) for (i in current...value) this[i] = elementDefault;
\t\treturn value;
\t}
`);
  // 9.5.2's constructor defaults length to 0 and fixed to false; the published one passes null through.
  // Flash fills the elements a Vector.<int>, Vector.<uint>, Vector.<Number> or Vector.<Boolean> grows by with 0
  // or false. The npm vector is a JavaScript array with no element type, so, as on OpenFL's Haxe route, the
  // element type picks the constructor (@:multiType), which gives the array its default (VectorData.__create),
  // and the length setter fills with it. The @:to functions are not inline, as on OpenFL's Haxe route on
  // JavaScript: an inline one is not resolved for an abstract over Int such as UInt.
  const constructor = `\tpublic function new(?length:Int, ?fixed:Bool, ?array:Array<T>):Void
\t{
\t\tif (array != null)
\t\t{
\t\t\tthis = VectorData.ofArray(array);
\t\t}
\t\telse
\t\t{
\t\t\tthis = new VectorData(length, fixed);
\t\t}
\t}
`;
  if (published.split(constructor).length !== 2) throw new Error('The published Vector constructor changed shape');
  const head = 'abstract Vector<T>(VectorData<T>) from VectorData<T>\n';
  if (published.split(head).length !== 2) throw new Error('The published Vector declaration changed shape');
  const to = (name, constraint, value) => `\t@:to @:noCompletion private static function ${name}<T:${constraint}>(t:VectorData<T>, length:Null<Int>, fixed:Null<Bool>, array:Array<T>):VectorData<T>
\t{
\t\treturn VectorData.__create(length, fixed, array, ${value});
\t}
`;
  // Methods that make a vector from this one's elements keep its element default
  const like = (text) => text.replace(/return (cast )?VectorData\.ofArray\((.*)\);$/m, 'return $1VectorData.__like(this, VectorData.ofArray($2));');
  for (const method of ['concat', 'copy', 'slice', 'splice', 'filter']) {
    const start = published.indexOf(`\tpublic inline function ${method}(`);
    if (start < 0) throw new Error(`The published Vector ${method} changed shape`);
    const end = published.indexOf('\n\t}\n', start) + 4;
    const body = published.slice(start, end);
    const kept = method === 'concat' ? body.split('\n').map(line => like(line)).join('\n') : like(body);
    if (kept === body) throw new Error(`The published Vector ${method} makes no array`);
    published = published.slice(0, start) + kept + published.slice(end);
  }
  const ofArray = '\tpublic static function ofArray<T>(a:Array<T>):VectorData<T>;\n';
  if (published.split(ofArray).length !== 2) throw new Error('The published VectorData ofArray changed shape');
  published = published.replace(ofArray, ofArray
    + '\t@:noCompletion public static function __create<T>(length:Null<Int>, fixed:Null<Bool>, array:Array<T>, elementDefault:Dynamic):VectorData<T>;\n'
    + '\t@:noCompletion public static function __like<T>(source:Dynamic, result:VectorData<T>):VectorData<T>;\n');
  return published
    .replace(head, '@:multiType(T)\n' + head)
    .replace(constructor, '\tpublic function new(length:Null<Int> = 0, fixed:Null<Bool> = false, array:Array<T> = null):Void;\n\n'
      + to('toBoolVector', 'Bool', 'false') + '\n' + to('toIntVector', 'Int', '0') + '\n' + to('toFloatVector', 'Float', '0') + '\n'
      + '\t@SuppressWarnings("checkstyle:Dynamic")\n' + to('toNullVector', 'Null<Dynamic>', 'null'))
    .replace(push, `\t#if (haxe_ver >= 4.2)
\toverload extern public inline function push(value:T):Int
\t{
\t\treturn __pushValues([value]);
\t}

\toverload extern public inline function push(args:haxe.Rest<T>):Int
\t{
\t\treturn __pushValues(args.toArray());
\t}

\t@:noCompletion private function __pushValues(values:Array<T>):Int
\t{
\t\treturn this.fixed ? this.length : untyped js.Syntax.code("Array.prototype.push.apply")(this, values);
\t}

\tpublic inline static function ofValues<T>(...values:T):Vector<T>
\t{
\t\treturn new Vector<T>(null, null, values.toArray());
\t}
\t#else
${push}\t#end
`)
    .replace(unshift, `\t#if (haxe_ver >= 4.2)
\toverload extern public inline function unshift(value:T):Void
\t{
\t\t__unshiftValues([value]);
\t}

\toverload extern public inline function unshift(args:haxe.Rest<T>):Void
\t{
\t\t__unshiftValues(args.toArray());
\t}

\t@:noCompletion private function __unshiftValues(values:Array<T>):Void
\t{
\t\tif (!this.fixed) untyped js.Syntax.code("Array.prototype.unshift.apply")(this, values);
\t}
\t#else
${unshift}\t#end
`);
}

// --- Dictionary -------------------------------------------------------------------------------------

// The published Dictionary extern is a plain object, so object keys are converted to strings and two
// distinct objects collide. The module exports the runtime Dictionary, which keys objects by identity
// (weakly when asked), as Flash does. The extern becomes OpenFL 9.5.2's abstract API over that class,
// reaching its operations through the constructor.
export function dictionaryModule(published) {
  if (!/^abstract Dictionary<K, V>\(Dynamic\)$/mu.test(published)) throw new Error('The published Dictionary extern changed shape');
  return `package openfl.utils;

// Generated: OpenFL 9.5.2's Dictionary API over the runtime Dictionary, which keys objects by identity.
@:jsRequire("openfl/utils/Dictionary", "default")
extern class DictionaryData
{
\tpublic function new(weakKeys:Bool = false);
}

abstract Dictionary<K, V>(DictionaryData)
{
\tpublic inline function new(weakKeys:Bool = false)
\t{
\t\tthis = new DictionaryData(weakKeys);
\t}

\tpublic inline function exists(key:K):Bool
\t{
\t\treturn operations().has(key, this);
\t}

\t@:arrayAccess public inline function get(key:K):V
\t{
\t\treturn operations().get(this, key);
\t}

\tpublic inline function remove(key:K):Bool
\t{
\t\tif (!operations().has(key, this)) return false;
\t\toperations().remove(this, key);
\t\treturn true;
\t}

\t@:arrayAccess public inline function set(key:K, value:V):V
\t{
\t\treturn operations().set(this, key, value);
\t}

\tpublic inline function iterator():Iterator<K>
\t{
\t\tfinal keys:Array<K> = js.Syntax.code("Array.from({0})", operations().keys(this));
\t\treturn keys.iterator();
\t}

\tpublic inline function each():Iterator<V>
\t{
\t\tfinal values:Array<V> = js.Syntax.code("Array.from({0})", operations().values(this));
\t\treturn values.iterator();
\t}

\tpublic inline function keyValueIterator():KeyValueIterator<K, V>
\t{
\t\tfinal keys:Array<K> = js.Syntax.code("Array.from({0})", operations().keys(this));
\t\tfinal pairs:Array<{key:K, value:V}> = [for (key in keys) {key: key, value: operations().get(this, key)}];
\t\treturn pairs.iterator();
\t}

\t@:noCompletion private static inline function operations():Dynamic
\t{
\t\treturn js.Syntax.code("{0}[Symbol.for(\\"openfl.dictionaryOps\\")]", DictionaryData);
\t}
}
`;
}
