// Captures the browser overlays (test/fixtures/<scenario>.browser.json) from stock OpenFL and Lime's HTML5 build in
// Chromium, as the base fixtures are captured on the interpreter (capture.hxml). Run from the repository root with
// HAXELIB_PATH naming a registry that holds the pinned stock releases (the capture guard checks their sources):
//
//   node test/harness/capture-html5.mjs --browser /usr/bin/chromium [--write] [scenario ...]
//   node test/harness/capture-html5.mjs --browser <chromium> --dump <dir> scenario ...
//
// --dump writes each named scenario's whole stock capture to <dir>/<scenario>.json, overlay or not, so two browser
// builds can be compared with diff; it writes no fixture.
// With no scenario, it captures every scenario that has a browser overlay. Each overlay keeps the fields it already
// overlays: the browser capture supplies their values. Without --write it prints what would change.
import { spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { runBrowser } from './browser-host.mjs';

const argv = process.argv.slice(2);
const browserIndex = argv.indexOf('--browser');
const browser = browserIndex >= 0 ? argv[browserIndex + 1] : process.env.CHROMIUM_BINARY ?? 'chromium';
const write = argv.includes('--write');
const dumpIndex = argv.indexOf('--dump');
const dump = dumpIndex >= 0 ? path.resolve(argv[dumpIndex + 1]) : null;
const named = argv.filter((arg, index) => !arg.startsWith('--') && argv[index - 1] !== '--browser' && argv[index - 1] !== '--dump');
const root = process.cwd();
const fixtures = path.join(root, 'test/fixtures');
const overlays = readdirSync(fixtures, { recursive: true })
  .filter((name) => name.endsWith('.browser.json'))
  .map((name) => name.slice(0, -'.browser.json'.length).split(path.sep).join('/'));
const scenarios = named.length > 0 ? named : overlays;
if (dump && named.length === 0) throw new Error('--dump needs the scenarios to capture');
for (const scenario of dump ? [] : scenarios) {
  if (!overlays.includes(scenario)) throw new Error(`${scenario} has no browser overlay (test/fixtures/${scenario}.browser.json)`);
}

const output = mkdtempSync(path.join(os.tmpdir(), 'openfl-html5-capture-'));
try {
  let changed = 0;
  for (const scenario of scenarios) {
    const compile = spawnSync('haxe', ['-cp', 'test/harness/src', '-main', 'harness.Main', '-lib', 'lime:8.4.0', '-lib', 'openfl:9.6.0',
      '-D', 'html5', '-D', 'harness_capture', '-D', 'harness_browser_esm', '-D', `harness_scenario=${scenario}`,
      '-js', path.join(output, 'bundle.mjs')], { encoding: 'utf8' });
    if (compile.status !== 0) throw new Error(`Compiling the ${scenario} capture failed:\n${compile.stdout}${compile.stderr}`);
    const result = await runBrowser(browser, root, output, [scenario]);
    const line = result.stdout.split('\n').find((text) => text.startsWith(`FIXTURE test/fixtures/${scenario}.json `));
    if (!line) throw new Error(`The browser did not capture ${scenario}:\n${result.stdout}${result.stderr ?? ''}`);
    const captured = JSON.parse(JSON.parse(line.slice(line.indexOf(' ', 'FIXTURE '.length) + 1)));
    if (dump) {
      const file = path.join(dump, `${scenario}.json`);
      mkdirSync(path.dirname(file), { recursive: true });
      writeFileSync(file, JSON.stringify(captured, null, 2) + '\n');
      console.log(`${scenario}: stock capture written to ${file}`);
      continue;
    }
    const file = path.join(fixtures, `${scenario}.browser.json`);
    const overlay = JSON.parse(readFileSync(file, 'utf8'));
    const next = {};
    for (const field of Object.keys(overlay)) {
      if (!(field in captured)) throw new Error(`The ${scenario} capture has no ${field}, which its overlay holds`);
      next[field] = captured[field];
    }
    const text = JSON.stringify(next, null, 2) + '\n';
    if (text === readFileSync(file, 'utf8')) {
      console.log(`${scenario}: browser overlay unchanged`);
      continue;
    }
    changed++;
    console.log(`${scenario}: browser overlay ${write ? 'written' : 'differs'}`);
    if (write) writeFileSync(file, text);
  }
  if (!dump) console.log(`${changed} overlay(s) ${write ? 'written' : 'to write'}`);
} finally {
  rmSync(output, { recursive: true, force: true });
}
