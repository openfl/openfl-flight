// Shared by the OpenFL UMD factory and the npm ESM Dictionary module.
function createDictionaryRuntime() {
  const dictionaries = new WeakMap();
  const collectedKeys = typeof FinalizationRegistry === 'function' ? new FinalizationRegistry(({ index, ref }) => {
    index.deref()?.delete(ref);
  }) : null;
  const isObjectKey = key => key !== null && (typeof key === 'object' || typeof key === 'function');
  const hasOwn = (target, key) => Object.prototype.hasOwnProperty.call(target, key);

  function Dictionary(weakKeys) {
    if (weakKeys && this instanceof Dictionary) {
      const refs = new Set();
      dictionaries.set(this, { entries: new WeakMap(), refs, index: collectedKeys ? new WeakRef(refs) : null });
    }
  }

  // The published constructor also exposes these legacy function properties.
  // ESM evaluates the same definition in strict mode, where they are inherited.
  if (!hasOwn(Dictionary, 'caller')) {
    Object.defineProperties(Dictionary, { arguments: { value: null }, caller: { value: null } });
  }

  function get(receiver, key) {
    if (receiver instanceof Dictionary) {
      if (isObjectKey(key)) return dictionaries.get(receiver)?.entries.get(key)?.value;
      if (key === '__proto__' && !hasOwn(receiver, key)) return undefined;
    }
    return receiver[key];
  }

  function set(receiver, key, value) {
    if (receiver instanceof Dictionary) {
      if (isObjectKey(key)) {
        let state = dictionaries.get(receiver);
        if (!state) {
          state = { entries: new Map() };
          dictionaries.set(receiver, state);
        }
        const entry = state.entries.get(key);
        if (entry) {
          entry.value = value;
        } else if (state.refs) {
          const ref = new WeakRef(key);
          state.entries.set(key, { value, ref });
          state.refs.add(ref);
          collectedKeys?.register(key, { index: state.index, ref }, ref);
        } else {
          state.entries.set(key, { value });
        }
        return value;
      }
      // A dynamic ActionScript property named __proto__ is an ordinary entry.
      if (key === '__proto__' && !hasOwn(receiver, key)) {
        Object.defineProperty(receiver, key, { value, writable: true, enumerable: true, configurable: true });
        return value;
      }
    }
    receiver[key] = value;
    return value;
  }

  function remove(receiver, key) {
    if (receiver instanceof Dictionary && isObjectKey(key)) {
      const state = dictionaries.get(receiver);
      const entry = state?.entries.get(key);
      if (entry) {
        state.entries.delete(key);
        if (entry.ref) {
          state.refs.delete(entry.ref);
          collectedKeys?.unregister(entry.ref);
        }
      }
      return true;
    }
    return delete receiver[key];
  }

  function has(key, receiver) {
    if (receiver instanceof Dictionary) {
      if (isObjectKey(key)) return dictionaries.get(receiver)?.entries.has(key) ?? false;
      if (key === '__proto__') return hasOwn(receiver, key);
    }
    return key in receiver;
  }

  function reference(receiver, key) {
    // Capture the operands once. Ordinary JS access still performs its own
    // key conversion on each access, including calls to user-defined hooks.
    return {
      get value() { return get(receiver, key); },
      set value(value) { set(receiver, key, value); },
    };
  }

  function* keys(receiver) {
    const dictionary = receiver instanceof Dictionary;
    for (const key in receiver) {
      if (!dictionary) {
        yield key;
        continue;
      }
      const index = +key;
      // AVMPlus enumerates canonical non-negative 28-bit integer names as numbers.
      yield Number.isInteger(index) && index >= 0 && index < 0x10000000 && String(index) === key ? index : key;
    }
    if (!dictionary) return;
    const state = dictionaries.get(receiver);
    if (!state) return;
    if (!state.refs) {
      yield* state.entries.keys();
      return;
    }
    for (const ref of state.refs) {
      const key = ref.deref();
      if (key !== undefined) yield key;
    }
  }

  function* values(receiver) {
    for (const key of keys(receiver)) yield get(receiver, key);
  }

  function method(receiver, key) {
    const value = get(receiver, key);
    return typeof value === 'function' ? Function.prototype.bind.call(value, receiver) : value;
  }

  const operations = { get, set, remove, has, reference, keys, values, method };
  // The npm Haxe externs reach the identity-keyed operations through the constructor, on UMD and ESM alike.
  Object.defineProperty(Dictionary, Symbol.for('openfl.dictionaryOps'), { value: operations });
  return { Dictionary, operations };
}
