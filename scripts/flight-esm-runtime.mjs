const haxeTypeMarkers = {
  $Int: '{}',
  $Dynamic: '{}',
  $Float: 'Number',
  $Bool: 'Boolean',
  $Class: '{}',
  $Enum: '{}',
};

// Haxe's expressions reference these type markers in generated checked casts.
// Flight's ESM generator can omit their declarations under full DCE.
export function withHaxeRuntime(source) {
  const markers = [];
  for (const [name, value] of Object.entries(haxeTypeMarkers)) {
    const symbol = `\\${name}\\b`;
    if (new RegExp(symbol, 'u').test(source) && !new RegExp(`\\b(?:var|let|const)\\s+${symbol}`, 'u').test(source)) {
      markers.push(`var ${name} = ${value};`);
    }
  }
  // Haxe also saves the receiver of nested method closures in this scratch variable.
  if (/\$_\s*=/u.test(source) && !/\b(?:var|let|const)\s+\$_(?=[\s,;=])/u.test(source)) {
    markers.push('var $_;');
  }
  if (markers.length > 0) source = markers.join('\n') + '\n' + source;

  // Dynamic reads of .iterator capture a method, including the Haxe Array factory.
  if (/\$iterator\s*\(/u.test(source) && !/function\s+\$iterator\s*\(/u.test(source)) {
    source += `
function $iterator(owner) {
  if (owner instanceof Array) return () => $getIterator(owner);
  const iterator = owner.iterator;
  return typeof iterator === 'function' ? $bind(owner, iterator) : iterator;
}
`;
  }

  // Haxe's expression generator also emits identity-preserving method closures.
  if (!/\$bind\s*\(/u.test(source) || /function\s+\$bind\s*\(/u.test(source)) return source;
  return source + `
function $bind(owner, method) {
  if (method == null) return null;
  if (method.__id__ == null) {
    globalThis.$haxeUID ??= 0;
    method.__id__ = globalThis.$haxeUID++;
  }
  const closures = owner.hx__closures__ ??= {};
  return closures[method.__id__] ??= method.bind(owner);
}
`;
}
