// Haxe's JS expression generator can emit method closures. Flight's scoped
// ESM generator does not currently emit their identity-preserving binder.
export function withClosureBinding(source) {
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
