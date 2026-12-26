#!/usr/bin/env node
// flight-hx's hxcpp facade (`flight._cpp._fn`) still declares some pointer parameters as `cpp.Star<cpp.Void>` where
// the C function, and the raw `flight.nativeapi` extern for it, take a typed pointer such as `const float *`.
// hxcpp then passes `void *`, which C++ does not convert, so every call fails to compile. This routes just those
// facade functions through a forwarder that casts each argument to the C parameter type. Remove it once the facade
// carries the raw extern's pointer types (agents/flight-upstream.md, d3f6ae64 re-pin).
import { existsSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const forwarder = `#pragma once
#include "flight_ffi.h"
// Written by openfl-flight's lime/tools/flight/flight-typed-calls.mjs: calls a Flight C function with each argument cast to its
// declared parameter type, for hxcpp facade functions that still declare a typed pointer parameter as void *.
namespace flight_typed_call {
template <class F> struct Call;
template <class R, class... P> struct Call<R (*)(P...)> {
  R (*fn)(P...);
  template <class... A> R operator()(A... args) const { return fn(((P)args)...); }
};
}
#define FLIGHT_TYPED_CALL(f) (::flight_typed_call::Call<decltype(&f)>{&f})
`;

const declaration = /@:native\("(flight_\w+)"\)\s*\n\s*public static function \w+\(([^)]*)\)/g;

function parameterTypes(list) {
  return list.split(',').filter(part => part.includes(':')).map(part => part.slice(part.indexOf(':') + 1).trim());
}

function typed(type) {
  return /^cpp\.(Raw(Const)?Pointer|Star)<cpp\.(?!Void>)/.test(type);
}

export function applyTypedCalls(sdk) {
  const include = path.join(sdk, 'native/include');
  const header = path.join(include, 'flight_ffi.h');
  if (!existsSync(header)) throw new Error('No flight_ffi.h in ' + include);
  const roots = [];
  const visit = directory => {
    for (const entry of readdirSync(directory, { withFileTypes: true })) {
      if (!entry.isDirectory()) continue;
      const child = path.join(directory, entry.name);
      if (entry.name === 'flight' && existsSync(path.join(child, 'nativeapi')) && existsSync(path.join(child, '_cpp/_fn'))) roots.push(child);
      else visit(child);
    }
  };
  visit(sdk);
  if (roots.length === 0) throw new Error('No flight-hx externs found in ' + sdk);
  let rewritten = 0;
  for (const root of roots) {
    const raw = new Map();
    for (const name of readdirSync(path.join(root, 'nativeapi'))) {
      for (const match of readFileSync(path.join(root, 'nativeapi', name), 'utf8').matchAll(declaration)) {
        raw.set(match[1], parameterTypes(match[2]));
      }
    }
    const facade = path.join(root, '_cpp/_fn');
    for (const name of readdirSync(facade)) {
      const file = path.join(facade, name);
      const source = readFileSync(file, 'utf8');
      const result = source.replace(declaration, (whole, symbol, list) => {
        const own = parameterTypes(list);
        const native = raw.get(symbol);
        if (!native || native.length !== own.length) return whole;
        if (!own.some((type, index) => type === 'cpp.Star<cpp.Void>' && typed(native[index]))) return whole;
        rewritten++;
        return whole.replace(`@:native("${symbol}")`, `@:native("FLIGHT_TYPED_CALL(${symbol})")`);
      });
      if (result === source) continue;
      // flight_ffi.h is checksummed by flight-hx, so each rewritten class includes the forwarder itself.
      if (!result.includes('\nextern class ')) throw new Error('Unexpected facade layout in ' + file);
      writeFileSync(file, result.replace('\nextern class ', '\n@:include("flight_typed_call.h")\nextern class '));
    }
  }
  writeFileSync(path.join(include, 'flight_typed_call.h'), forwarder);
  return rewritten;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  if (process.argv.length !== 3) throw new Error('Usage: node scripts/flight-typed-calls.mjs <Flight desktop package>');
  console.log(`Typed Flight calls: ${applyTypedCalls(path.resolve(process.argv[2]))} hxcpp facade functions`);
}
