#!/usr/bin/env node
// Writes flight_typed_call.h into the desktop package's include directory. openfl's own hxcpp externs over
// Flight's C API (FlightDesktopFilterEffects) declare some pointer parameters
// as cpp.Star<cpp.Void> where the C function takes a typed pointer such as `const float *`; hxcpp then passes `void *`,
// which C++ does not convert, so those calls go through this forwarder, which casts each argument to the C parameter
// type. From flight-hx 9260bd3d flight-hx's own facades carry the typed pointers, so its externs are no longer rewritten.
// Remove it once FlightDesktopFilterEffects calls flight.nativeapi.
import { existsSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const forwarder = `#pragma once
#include "flight_ffi.h"
// Written by openfl-flight's lime/tools/flight/flight-typed-calls.mjs: calls a Flight C function with each argument cast to its
// declared parameter type, for lime-flight's hxcpp externs that declare a typed pointer parameter as void *.
namespace flight_typed_call {
template <class F> struct Call;
template <class R, class... P> struct Call<R (*)(P...)> {
  R (*fn)(P...);
  template <class... A> R operator()(A... args) const { return fn(((P)args)...); }
};
}
#define FLIGHT_TYPED_CALL(f) (::flight_typed_call::Call<decltype(&f)>{&f})
`;

export function writeTypedCallHeader(sdk) {
  const include = path.join(sdk, 'native/include');
  if (!existsSync(path.join(include, 'flight_ffi.h'))) throw new Error('No flight_ffi.h in ' + include);
  writeFileSync(path.join(include, 'flight_typed_call.h'), forwarder);
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  if (process.argv.length !== 3) throw new Error('Usage: node lime/tools/flight/flight-typed-calls.mjs <Flight desktop package>');
  writeTypedCallHeader(path.resolve(process.argv[2]));
}
