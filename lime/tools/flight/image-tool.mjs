#!/usr/bin/env node
// lime-flight's image tool: what Lime's tools do with SVG icons through svg.n, on every target and with no native
// build: the svg library Lime builds svg.n from (lime/tools/vendor/svg) runs in Haxe's interpreter, over stand-in
// openfl types that rasterise in Haxe as stock's Cairo does (svg-raster/SVGRaster.hx). Run with svg.n's arguments:
//
//   node lime/tools/flight/image-tool.mjs process <svg> <width> <height> <png>
import { spawnSync } from 'node:child_process';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const raster = path.join(root, 'tools/flight/svg-raster');
const args = process.argv.slice(2).map((arg, index) => index === 1 || index === 4 ? path.resolve(arg) : arg);
const result = spawnSync('haxe', ['-cp', raster, '-cp', path.join(root, 'tools/vendor/svg'), '-cp', path.join(root, 'tools/support'),
  '-cp', path.join(raster, 'stand'), '-main', 'SVGRaster', '--run', 'SVGRaster', ...args], { stdio: 'inherit' });
if (result.error) {
  process.stderr.write(`Could not run haxe to draw the SVG: ${result.error.message}\n`);
  process.exit(1);
}
process.exit(result.status ?? 1);
