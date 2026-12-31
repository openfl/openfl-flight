#!/usr/bin/env node
// lime-flight's image tool: what Lime's tools do with SVG icons through svg.n, as a native application
// (image-tool/ImageTool.hx) built against lime-flight, openfl-flight and the svg library Lime builds svg.n from
// (lime/tools/vendor/svg). It is built once into lime-flight's cache for the Flight desktop package and the sources it
// compiles, then run with svg.n's arguments:
//
//   node lime/tools/flight/image-tool.mjs process <svg> <width> <height> <png>
//
// LIME_FLIGHT_IMAGE_TOOL_WEB=1 (an html5 build) never builds or runs a native program: it draws with the same svg
// library in Haxe's interpreter, over stand-in openfl types that rasterise in Haxe (svg-raster/SVGRaster.hx).
import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, renameSync, rmSync, statSync, writeFileSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { markCacheUsed, nativeCache, pruneUnusedCache } from './flight-toolchain.mjs';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
// The helper runs from its own folder (HashLink reads hlboot.dat from there), so the paths are made absolute
const args = process.argv.slice(2).map((arg, index) => index === 1 || index === 4 ? path.resolve(arg) : arg);
const web = process.env.LIME_FLIGHT_IMAGE_TOOL_WEB === '1';
// HashLink where it runs (x64, with a runtime built from source on Linux and macOS), hxcpp elsewhere
const target = process.arch === 'x64' && process.platform !== 'win32' ? 'hl' : 'cpp';

function walk(directory) {
  if (!existsSync(directory)) return [];
  return readdirSync(directory).flatMap(name => {
    const file = path.join(directory, name);
    return statSync(file).isDirectory() ? walk(file) : [file];
  });
}

function openflRoot() {
  if (process.env.OPENFL_FLIGHT_ROOT) return path.resolve(process.env.OPENFL_FLIGHT_ROOT);
  const sibling = path.join(root, '../openfl');
  if (existsSync(path.join(sibling, 'haxelib.json'))) return sibling;
  const result = spawnSync('haxelib', ['libpath', 'openfl'], { encoding: 'utf8' });
  const library = result.status === 0 ? result.stdout.trim() : null;
  if (library && existsSync(path.join(library, 'src/openfl/display/BitmapData.hx'))) return library;
  throw new Error('The image tool draws SVGs with openfl-flight, which is not installed (haxelib dev openfl <openfl-flight>/openfl)');
}

function flightPackage() {
  const answer = path.join(mkdtempSync(path.join(os.tmpdir(), 'lime-image-tool-')), 'package.txt');
  try {
    const result = spawnSync(process.execPath, [path.join(root, 'tools/flight/flight-native.mjs'), ...(target === 'hl' ? ['--hashlink'] : []),
      '--answer', answer], { stdio: ['ignore', 'inherit', 'inherit'] });
    if (result.status !== 0 || !existsSync(answer)) return null;
    return readFileSync(answer, 'utf8').trim();
  } finally {
    rmSync(path.dirname(answer), { recursive: true, force: true });
  }
}

/** The built helper's directory: <native cache>/image-tool-<key>, keyed by the package and every source it compiles */
function helper(packageDirectory) {
  const openfl = openflRoot();
  const hash = createHash('sha256');
  hash.update(`lime-flight-image-tool-1\n${target}\n${packageDirectory}\n`);
  const sources = [path.join(root, 'tools/flight/image-tool'), path.join(root, 'tools/vendor/svg'), path.join(root, 'tools/support'),
    path.join(root, 'src'), path.join(openfl, 'src')];
  for (const file of sources.flatMap(walk).filter(name => name.endsWith('.hx')).sort())
    hash.update(file + '\0').update(readFileSync(file));
  const cache = nativeCache();
  const directory = path.join(cache, `image-tool-${hash.digest('hex').slice(0, 16)}`);
  const program = path.join(directory, target === 'hl' ? 'app.hl' : 'ImageTool');
  if (existsSync(program)) {
    markCacheUsed(directory);
    return directory;
  }
  process.stderr.write('Building lime-flight\'s image tool (SVG icons)...\n');
  const building = `${directory}.building-${process.pid}`;
  rmSync(building, { recursive: true, force: true });
  mkdirSync(building, { recursive: true });
  try {
    const hxml = path.join(building, 'image-tool.hxml');
    writeFileSync(hxml, [`-cp ${path.join(root, 'tools/vendor/svg')}`, ''].join('\n'));
    const result = spawnSync(process.execPath, [path.join(root, 'tools/flight/build-flight-app.mjs'), target, packageDirectory,
      path.join(root, 'tools/flight/image-tool'), 'ImageTool', building, '', hxml],
      { stdio: ['ignore', 'ignore', 'inherit'], env: { ...process.env, OPENFL_FLIGHT_ROOT: openfl } });
    if (result.status !== 0) throw new Error('Could not build lime-flight\'s image tool');
    rmSync(directory, { recursive: true, force: true });
    renameSync(building, directory);
  } finally {
    rmSync(building, { recursive: true, force: true });
  }
  markCacheUsed(directory);
  pruneUnusedCache(cache, name => name.startsWith('image-tool-'), directory);
  return directory;
}

/** svg.n's process command in Haxe's interpreter: the svg library, and stand-ins for the openfl types it draws with */
function rasterizeInHaxe() {
  const raster = path.join(root, 'tools/flight/svg-raster');
  const result = spawnSync('haxe', ['-cp', raster, '-cp', path.join(root, 'tools/vendor/svg'), '-cp', path.join(root, 'tools/support'),
    '-cp', path.join(raster, 'stand'), '-main', 'SVGRaster', '--run', 'SVGRaster', ...args], { stdio: 'inherit' });
  if (result.error) throw new Error(`Could not run haxe to draw the SVG: ${result.error.message}`);
  return result.status ?? 1;
}

try {
  if (web) process.exit(rasterizeInHaxe());
  const packageDirectory = flightPackage();
  if (packageDirectory == null) throw new Error('The Flight desktop package the image tool needs could not be built');
  const directory = helper(packageDirectory);
  const command = target === 'hl' ? path.join(directory, process.platform === 'win32' ? 'hl.exe' : 'hl') : path.join(directory, 'ImageTool');
  const commandArgs = target === 'hl' ? [path.join(directory, 'app.hl'), ...args] : args;
  const library = process.platform === 'darwin' ? 'DYLD_LIBRARY_PATH' : 'LD_LIBRARY_PATH';
  // Headless: the tool draws into bitmaps and opens no window
  const result = spawnSync(command, commandArgs, { stdio: 'inherit', cwd: directory,
    env: { ...process.env, [library]: directory + (process.env[library] ? path.delimiter + process.env[library] : ''), SDL_VIDEODRIVER: process.env.SDL_VIDEODRIVER ?? 'dummy', SDL_AUDIODRIVER: 'dummy' } });
  process.exit(result.status ?? 1);
} catch (error) {
  process.stderr.write(`${error.message}\n`);
  process.exit(1);
}
