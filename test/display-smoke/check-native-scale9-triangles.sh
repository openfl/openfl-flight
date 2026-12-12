#!/bin/sh
set -eu

fixture_dir=$(dirname "$0")/../fixtures/display
fixture=scale9-triangle-paint.json
title='Stage scale9 triangle overlap'
label='scale9 triangle paint'
ready=OPENFL_TRIANGLE_OVERLAP_READY
if [ "${1:-}" = --gradient-strokes ]; then
  fixture=scale9-gradient-strokes.json
  title='Stage scale9 gradient strokes'
  label='scale9 gradient strokes'
  ready=OPENFL_GRADIENT_STROKE_READY
  shift
elif [ "${1:-}" = --bitmap-strokes ]; then
  fixture=scale9-bitmap-strokes.json
  title='Stage scale9 bitmap strokes'
  label='scale9 bitmap strokes'
  ready=OPENFL_BITMAP_STROKE_READY
  shift
elif [ "${1:-}" = --shader-fills ]; then
  fixture=scale9-shader-fills.json
  title='Stage scale9 shader fills'
  label='scale9 shader fills'
  ready=OPENFL_SHADER_FILL_READY
  shift
elif [ "${1:-}" = --shader-quads ]; then
  fixture=scale9-shader-quads.json
  title='Stage scale9 shader quads'
  label='scale9 shader quads'
  ready=OPENFL_SHADER_QUADS_READY
  shift
elif [ "${1:-}" = --shader-quad-atlas ]; then
  fixture=shader-quad-atlas.json
  title='OpenFL shader quad atlas'
  label='shader quad atlas and vertex attributes'
  ready=OPENFL_SHADER_QUAD_ATLAS_READY
  shift
fi
if [ "$#" -eq 0 ]; then
  printf '%s\n' 'Supply the native probe command and its arguments.' >&2
  exit 2
fi
work=$(mktemp -d)
mkdir "$work/storage"
SDL_VIDEO_DRIVER=x11 "$@" "$work/storage" > "$work/probe.log" 2>&1 &
probe=$!
cleanup() {
  kill "$probe" 2>/dev/null || true
  for _ in $(seq 1 20); do
    if ! kill -0 "$probe" 2>/dev/null; then break; fi
    sleep 0.05
  done
  kill -KILL "$probe" 2>/dev/null || true
  wait "$probe" 2>/dev/null || true
  rm -rf "$work"
}
trap cleanup EXIT
for _ in $(seq 1 180); do
  if grep -Fxq "$ready" "$work/probe.log"; then break; fi
  if ! kill -0 "$probe" 2>/dev/null; then break; fi
  sleep 0.05
done
if ! grep -Fxq "$ready" "$work/probe.log"; then
  cat "$work/probe.log" >&2
  exit 1
fi

window=
for _ in $(seq 1 45); do
  window=$(xdotool search --onlyvisible --pid "$probe" | head -n 1)
  if [ -z "$window" ]; then
    window=$(xdotool search --onlyvisible --name "^$title\$" | head -n 1)
  fi
  if [ -n "$window" ]; then break; fi
  sleep 0.05
done
if [ -z "$window" ] || ! timeout 3s import -window "$window" "$work/frame.png"; then
  printf '%s\n' 'The X11 probe window could not be captured.' >&2
  cat "$work/probe.log" >&2
  exit 1
fi

node --input-type=module - "$fixture_dir/$fixture" "$work/frame.png" "$label" <<'JS'
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';

const [, , fixture, frame, label] = process.argv;
const { desktop } = JSON.parse(readFileSync(fixture, 'utf8'));
const format = desktop.samples.map(([x, y]) => `%[hex:p{${x},${y}}]`).join(' ');
const pixels = execFileSync('convert', [frame, '-format', format, 'info:'], { encoding: 'utf8' })
  .trim().toUpperCase().split(' ').map(value => value.slice(0, 6));
for (const [index, [x, y, expected]] of desktop.samples.entries()) {
  const actual = pixels[index];
  assert.match(actual, /^[0-9A-F]{6}$/);
  assert([0, 2, 4].every(channel => Math.abs(Number.parseInt(actual.slice(channel, channel + 2), 16) -
    Number.parseInt(expected.slice(channel, channel + 2), 16)) <= desktop.maxChannelDelta),
    `Pixel (${x}, ${y}) was ${actual}, expected ${expected}`);
}
console.log(JSON.stringify(pixels));
console.log(`PASS ${label}`);
JS
