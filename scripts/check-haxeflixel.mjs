import assert from 'node:assert/strict';
import { spawn, spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { once } from 'node:events';
import {
  cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, realpathSync, rmSync, writeFileSync,
} from 'node:fs';
import { createServer } from 'node:http';
import path from 'node:path';
import { compareArtwork, compareBlendModes, compareMosaicPhases } from '../test/display-smoke/haxeflixel-artwork.mjs';

// Browser lanes inject the same Chromium canvas-upload workaround into the reference and the candidate page
// (test/display-smoke/canvas-upload-commit.mjs): under load Chromium can upload a 2D canvas as a WebGL texture
// without its latest draws, and real Lime and lime-flight both lose that race. It does not change either side's
// rendering, and thresholds are unchanged. See test/display-smoke/README.md.
const repo = path.resolve(import.meta.dirname, '..');
const args = process.argv.slice(2, 8);
const options = process.argv.slice(8);
const expanded = options.includes('--expanded');
const targetOption = options.find(value => value !== '--expanded');
if (args.length !== 6 || options.length > 2 || (targetOption && !['html5', 'linux'].includes(targetOption))) {
  throw new Error('Usage: check-haxeflixel.mjs <flixel archive> <demos archive> <reference Lime 8.4.0 release zip> <reference OpenFL> <flight-hx clone> <output> [html5|linux] [--expanded]');
}
const [flixelArchive, demosArchive, limeReference, openflReference, flight, output] = args.map(value => path.resolve(value));
const targets = targetOption ? [targetOption] : ['html5', 'linux'];
const linuxRuntime = process.env.HAXEFLIXEL_LINUX_RUNTIME ?? 'cpp';
assert.ok(['cpp', 'hl'].includes(linuxRuntime), 'Linux runtime must be cpp or hl');
const linuxHost = process.env.HAXEFLIXEL_LINUX_HOST;
assert.ok(!linuxHost || ['sdl', 'winit'].includes(linuxHost), 'Linux host must be sdl or winit');
const pins = JSON.parse(readFileSync(path.join(repo, 'test/harness/vendored-sources.json'), 'utf8'));
const browser = path.join(repo, 'test/display-smoke/check-browser.mjs');
const native = path.join(repo, 'test/display-smoke/check-haxeflixel-native.sh');
const artworkNative = path.join(repo, 'test/display-smoke/check-haxeflixel-artwork-native.mjs');
const gamepadFixture = path.join(repo, 'test/display-smoke/check-native-gamepad.sh');
const expandedCases = path.join(repo, 'test/display-smoke/haxeflixel-demos.json');
const requestedDemos = process.env.HAXEFLIXEL_DEMO?.split(',');
const cases = (expanded ? JSON.parse(readFileSync(expandedCases, 'utf8'))
  : [{ demo: 'Arcade/FlxInvaders' }, { demo: 'Platformers/Mode' }])
  .filter(({ demo }) => !requestedDemos || requestedDemos.includes(demo) || requestedDemos.includes(path.basename(demo)));
assert.ok(cases.length, `No HaxeFlixel demo matched ${requestedDemos}`);

verifyReference(openflReference, 'openfl', '9.6.0');
mkdirSync(output, { recursive: true });
const work = mkdtempSync(path.join(output, 'run-'));
// The stock reference pair is OpenFL 9.6.0 with Lime 8.4.0 (user decision, 2026-12-31): the pinned Lime release
// zip, with its pinned Haxelib dependencies read from the zip's directory. lime-flight's tools need nothing from
// either: they compile against lime-flight's own sources and carry the hxp and format modules they use.
assert.ok(limeReference.endsWith('.zip'), 'The Lime reference is the pinned Lime 8.4.0 release zip');
const referenceLimeVersion = pins['lime-8.4-release'].version;
const referenceLime = extractZip(limeReference, 'lime-8.4-release', 'reference-lime');
verifyReference(referenceLime, 'lime', referenceLimeVersion);
const referenceDependencies = {};
{
  const dependencyPins = pins['OpenFL suite Lime 8.4 dependencies'];
  const manifest = JSON.parse(readFileSync(path.join(referenceLime, 'haxelib.json'), 'utf8'));
  for (const [library, version] of Object.entries(manifest.dependencies ?? {})) {
    const pin = dependencyPins[library];
    assert.ok(pin, `No pin for the Lime 8.4 dependency ${library}`);
    const location = extractZip(path.join(path.dirname(limeReference), pin.archive), pin, `reference-${library}`);
    assert.equal(JSON.parse(readFileSync(path.join(location, 'haxelib.json'), 'utf8')).version, version, `${library} version`);
    referenceDependencies[library] = location;
  }
}
console.log(`Reference: real Lime ${referenceLimeVersion} with OpenFL 9.6.0`);
const flixel = extract(flixelArchive, 'haxeflixel');
const demos = extract(demosArchive, 'haxeflixel-demos');
// openfl-flight's library is the openfl haxelib 9.6.0, the release it tracks (user, 2026-12-25), so it is registered as it is.
const openfl = path.join(repo, 'openfl');
const candidateManifest = JSON.parse(readFileSync(path.join(openfl, 'haxelib.json'), 'utf8'));
assert.equal(candidateManifest.name, 'openfl', 'openfl-flight haxelib name');
assert.equal(candidateManifest.version, '9.6.0', 'openfl-flight haxelib version');

// HAXEFLIXEL_CANDIDATE=stock-openfl puts the unchanged OpenFL 9.6.0 library beside lime-flight: stock OpenFL
// over lime-flight, in the browser and natively, the parity gate that must match real Lime. Native stock OpenFL
// runs under SDL only: Winit draws through WGPU alone, and stock OpenFL has no WGPU renderer (user, 2026-12-23).
// The default candidate is openfl-flight everywhere, which follows Flash.
const candidateMode = process.env.HAXEFLIXEL_CANDIDATE ?? 'openfl-flight';
if (!['openfl-flight', 'stock-openfl'].includes(candidateMode)) throw new Error(`Unknown HAXEFLIXEL_CANDIDATE ${candidateMode}`);
assert.ok(candidateMode !== 'stock-openfl' || linuxHost !== 'winit', 'Stock OpenFL has no renderer under Winit; use sdl');
const runsStockOpenFL = target => candidateMode === 'stock-openfl';
const candidateDescription = target => runsStockOpenFL(target) ? 'stock OpenFL 9.6.0 over lime-flight' : 'openfl-flight';
const profiles = {
  reference: { lime: referenceLime, openfl: openflReference, flixel, ...referenceDependencies },
  candidate: { lime: path.join(repo, 'lime'), openfl: candidateMode === 'stock-openfl' ? openflReference : openfl, flixel, flight },
};
// The candidate registers flight as a user does (README, Get started): the pinned flight-hx clone. The lime tools take
// the browser bindings from it and Flight's desktop package from lime-flight's tools, which build that package once and caches
// it in lime/.native. It is built here, before the demos, so no demo build waits on it or builds it twice.
const desktopPackage = targets.includes('linux') ? flightDesktopPackage() : null;
// The package is stripped; the gamepad fixture reads SDL's internal addresses from the symbols lime-flight's tools keep beside it
const desktopSymbols = desktopPackage && path.join(`${desktopPackage}.symbols`, 'native/bin/Linux64/libflight_ffi.so.debug');
const sharedCppCache = process.env.HXCPP_COMPILE_CACHE;
const cppCache = targets.includes('linux') && (linuxRuntime === 'cpp' || (expanded && !process.env.HAXEFLIXEL_LINUX_RUNTIME))
  ? path.resolve(sharedCppCache || path.join(work, 'hxcpp-cache')) : null;
if (cppCache) mkdirSync(cppCache, { recursive: true });
const extraLibraries = {};
if (expanded) {
  for (const [name, variable] of [['flixel-ui', 'FLIXEL_UI_ARCHIVE'], ['flixel-addons', 'FLIXEL_ADDONS_ARCHIVE']]) {
    if (!process.env[variable]) continue;
    const location = extract(path.resolve(process.env[variable]), name);
    const manifest = JSON.parse(readFileSync(path.join(location, 'haxelib.json'), 'utf8'));
    assert.equal(manifest.name, name, `${variable} haxelib`);
    assert.equal(manifest.version, pins[name].version, `${variable} version`);
    if (name === 'flixel-ui') {
      // Flixel 6.2.1 added this enum case. Use the existing rectangular caret
      // outline on both paired builds in the disposable dependency copy.
      const inputText = path.join(location, 'flixel/addons/ui/FlxInputText.hx');
      const source = readFileSync(inputText, 'utf8');
      const outline = 'case OUTLINE_FAST, OUTLINE:';
      assert.equal(source.split(outline).length, 2, 'Expected the pinned Flixel UI caret outline');
      writeFileSync(inputText, source.replace(outline, 'case OUTLINE_FAST, OUTLINE, OUTLINE_CARDINAL:'));
    }
    extraLibraries[name] = location;
  }
}
const setups = Object.fromEntries(Object.entries(profiles).map(([name, libraries]) => {
  const root = path.join(work, name);
  const registry = path.join(root, '.haxelib');
  mkdirSync(registry, { recursive: true });
  const temporary = path.join(root, 'tmp');
  mkdirSync(temporary);
  const env = { ...process.env, HAXELIB_PATH: registry };
  if (process.env.HXCPP_HAXELIB) libraries.hxcpp = path.resolve(process.env.HXCPP_HAXELIB);
  for (const [library, location] of Object.entries({ ...libraries, ...extraLibraries })) {
    runSetup('haxelib', ['dev', library, location], root, env);
  }
  return [name, { root, env, temporary }];
}));

const results = [];
for (const target of targets) {
  const runtimes = target === 'html5' ? ['web'] : expanded && !process.env.HAXEFLIXEL_LINUX_RUNTIME ? ['hl', 'cpp'] : [linuxRuntime];
  for (const runtime of runtimes) {
    for (const entry of cases) {
      const testcase = target === 'linux' && entry.native ? { ...entry, ...entry.native } : entry;
      const name = path.basename(testcase.demo);
      const missing = (testcase.libraries ?? []).filter(library => !extraLibraries[library]);
      const references = new Map();
      const linuxHosts = candidateMode === 'stock-openfl' ? ['sdl'] : ['sdl', 'winit'];
      const hosts = expanded && target === 'linux' ? (linuxHost ? [linuxHost] : linuxHosts) : ['sdl'];
      for (const host of hosts) {
        const software = host === 'winit' && testcase.winitSoftware;
        const referenceHost = software ? 'cairo' : 'sdl';
        const paired = software ? { ...testcase, ...software } : testcase;
        if (!references.has(referenceHost)) {
          references.set(referenceHost, missing.length ? { result: 'setup failure', detail: `Missing ${missing.join(', ')}` }
            : await check('reference', paired, target, runtime, referenceHost));
        }
        let reference = references.get(referenceHost);
        const stockFailure = stockFailureRecord(testcase, target, runtime);
        if (stockFailure) {
          const key = `${referenceHost}:${stockFailure.substituteRuntime}`;
          if (!references.has(key)) {
            references.set(key, await acceptStockFailure(stockFailure, reference,
              () => check('reference', paired, target, stockFailure.substituteRuntime, referenceHost)));
          }
          reference = references.get(key);
        }
        const candidate = missing.length ? { result: 'setup failure', detail: reference.detail }
          : await check('candidate', paired, target, runtime, host);
        let comparison;
        if (expanded && ['PASS', 'KNOWN STOCK FAILURE'].includes(reference.result) && candidate.result === 'PASS') {
          try {
            const nativeGamepad = target === 'linux' && testcase.gamepad;
            const referenceFrame = testcase.compareBefore ? reference.before : reference.frame;
            const candidateFrame = testcase.compareBefore || nativeGamepad ? candidate.before : candidate.frame;
            // Flash is the standard for openfl-flight; stock OpenFL over lime-flight must match real Lime, so it
            // is compared with the reference like every other demo.
            if (testcase.guardedBlendFallbacks && !runsStockOpenFL(target)) {
              const assets = path.join(demos, testcase.demo, 'assets');
              const renderer = target === 'html5' ? 'browser' : referenceHost;
              comparison = compareBlendModes(referenceFrame, candidateFrame, paired, testcase.guardedBlendFallbacks[renderer],
                path.join(assets, 'top_small.png'), path.join(assets, 'bottom_small.png'));
            } else if (paired.mosaicPhase) {
              comparison = compareMosaicPhases(referenceFrame, candidateFrame, paired,
                path.join(demos, testcase.demo, 'assets/images/backdrop.png'));
            } else {
              comparison = compareArtwork(referenceFrame, candidateFrame, { ...paired, crop: paired.comparisonCrop ?? paired.crop });
            }
            if (testcase.regions && !comparison.regions) {
              const dimensions = [...testcase.size, ...testcase.size];
              comparison.regions = Object.fromEntries(Object.entries(testcase.regions).map(([name, region]) => {
                const crop = region.map((pixels, index) => pixels / dimensions[index]);
                return [name, compareArtwork(referenceFrame, candidateFrame, { ...paired, crop })];
              }));
            }
            if (testcase.minInputChange != null) {
              const inputProfile = { ...testcase, crop: testcase.inputCrop ?? testcase.crop,
                comparisonColor: testcase.inputComparisonColor ?? testcase.comparisonColor };
              const inputSides = nativeGamepad ? [candidate] : [reference, candidate];
              const changes = inputSides.map(side => compareArtwork(side.before, side.frame, inputProfile).changedPixels);
              if (nativeGamepad) comparison.inputCoverage = 'Flight virtual controller and shared disconnected baseline';
              comparison.inputChangedPixels = changes;
              if (changes.some(value => value < testcase.minInputChange)) {
                comparison.result = 'input did not change artwork';
                const input = nativeGamepad ? 'Flight input' : 'Reference and Flight input';
                comparison.detail = `${input} changed ${changes.map(value => (value * 100).toFixed(2)).join('% and ')}%`;
              }
            }
          } catch (error) {
            comparison = { result: 'artwork mismatch', detail: error.message };
          }
          comparison = applyKnownDivergence(testcase, target, comparison);
        }
        results.push({ name, target, candidateRuns: candidateDescription(target), ...(target === 'linux' ? { runtime } : {}),
          ...(expanded ? { host: target === 'html5' ? 'browser' : host, referenceHost: target === 'html5' ? 'browser' : referenceHost, comparison } : {}),
          reference, candidate });
        console.log(target, runtime, host, name, 'reference', reference.result, 'candidate', candidate.result,
          comparison?.detail ?? (comparison ? artworkSummary(comparison) : ''));
        writeFileSync(path.join(output, 'result.json'), JSON.stringify(results, null, 2) + '\n');
      }
    }
  }
}
if (results.some(row => row.candidate.result !== 'PASS' || !['PASS', 'KNOWN STOCK FAILURE'].includes(row.reference.result)
  || (expanded && !['PASS', 'KNOWN DIVERGENCE'].includes(row.comparison?.result)))) process.exitCode = 1;
if (cppCache && !sharedCppCache && !process.exitCode) rmSync(cppCache, { recursive: true, force: true });

function artworkSummary(comparison) {
  const raw = `${(comparison.changedPixels * 100).toFixed(2)}%`;
  const checked = comparison.checkedChangedPixels;
  return `artwork ${comparison.result} (${checked == null ? raw : `${(checked * 100).toFixed(2)}% checked, ${raw} raw`})`;
}

function extract(filename, name) {
  verifyArchive(filename, name);
  const directory = path.join(work, name);
  mkdirSync(directory);
  runSetup('tar', ['-xzf', filename, '--strip-components=1', '-C', directory], work);
  return directory;
}

// A recorded crash of stock itself on one runtime, such as a bug in the pinned real Lime that the pinned hxcpp catches
// (haxeflixel-demos.json, stockRuntimeFailure). It is accepted only when stock's runtime log shows the recorded thrown
// value with the recorded function as the innermost frame of its stack; any other stock failure still fails the row.
// The candidate must still run, and its artwork is compared with stock on substituteRuntime. A stock that runs again
// fails the row, so the record is removed.
function stockFailureRecord(testcase, target, runtime) {
  const record = testcase.stockRuntimeFailure;
  return record && record.target === target && record.runtime === runtime ? record : null;
}

async function acceptStockFailure(record, reference, substitute) {
  if (reference.result === 'PASS') {
    return { ...reference, result: 'stock runtime failure no longer reproduces', detail: `Remove the record: ${record.record}` };
  }
  if (reference.result !== 'runtime failure') return reference;
  const log = readFileSync(path.join(output, reference.logDirectory, 'gate-runtime.log'), 'utf8').replace(/\x1b\[[0-9;]*m/g, '');
  const lines = log.split('\n').map(line => line.trim());
  const innermost = lines.find(line => line.startsWith('Called from '));
  const thrown = lines.some(line => line === record.message || line === `Error : ${record.message}`);
  if (!thrown || !innermost || !innermost.startsWith(`Called from ${record.frame} `)) return reference;
  const stock = await substitute();
  if (stock.result !== 'PASS') return { ...stock, detail: `Stock on ${record.substituteRuntime}: ${stock.detail}` };
  return { ...stock, result: 'KNOWN STOCK FAILURE', stockRuntimeFailure: record, crashed: reference,
    detail: `Stock exits with "${record.message}" from ${record.frame} on ${record.runtime}; the candidate's artwork is ` +
      `compared with stock on ${record.substituteRuntime}. ${record.reason} See ${record.record}.` };
}

// A recorded divergence of a lane from the reference, such as a known bug in the pinned real Lime. A mismatch
// within its bound is reported as a known divergence rather than a failure; a row that passes again fails, so the
// record is removed. Thresholds are unchanged, and a mismatch above the bound still fails.
function applyKnownDivergence(testcase, target, comparison) {
  const record = (testcase.knownDivergences ?? []).find(entry => entry.target === target
    && entry.candidate === candidateMode && entry.referenceLime === referenceLimeVersion);
  if (!record) return comparison;
  if (comparison.result === 'PASS') {
    return { ...comparison, result: 'known divergence no longer reproduces', detail: `Remove the record: ${record.record}` };
  }
  const measured = comparison.checkedChangedPixels ?? comparison.changedPixels;
  if (comparison.result !== 'artwork mismatch' || !(measured <= record.maxDifference)) return comparison;
  return { ...comparison, result: 'KNOWN DIVERGENCE', knownDivergence: record,
    detail: `known divergence (${(measured * 100).toFixed(2)}%, recorded up to ${record.maxDifference * 100}%): ${record.reason} See ${record.record}.` };
}

function verifyArchive(filename, name) {
  assert.equal(createHash('sha256').update(readFileSync(filename)).digest('hex'), pins[name].sha256, `${name} archive checksum`);
}

// A Haxelib release zip, whose files sit at its root, checked against its pin (a vendored-sources name or entry)
function extractZip(filename, pin, name) {
  const entry = typeof pin === 'string' ? pins[pin] : pin;
  assert.equal(createHash('sha256').update(readFileSync(filename)).digest('hex'), entry.sha256, `${name} archive checksum`);
  const directory = path.join(work, name);
  mkdirSync(directory);
  runSetup('unzip', ['-q', filename, '-d', directory], work);
  return directory;
}

function verifyReference(directory, name, version) {
  const manifest = JSON.parse(readFileSync(path.join(directory, 'haxelib.json'), 'utf8'));
  assert.equal(manifest.name, name);
  assert.equal(manifest.version, version);
  const source = realpathSync(path.join(directory, manifest.classPath || 'src', name));
  const files = readdirSync(source, { recursive: true, withFileTypes: true })
    .filter(entry => entry.isFile())
    .map(entry => path.relative(source, path.join(entry.parentPath, entry.name)).split(path.sep).join('/'))
    .sort();
  const digest = createHash('sha256').update(files.map(filename =>
    filename + '\0' + createHash('sha256').update(readFileSync(path.join(source, filename))).digest('hex')).join('\n')).digest('hex');
  const pin = readFileSync(path.join(repo, `test/harness/${name}-${version}-source.sha256`), 'utf8').trim();
  assert.equal(digest, pin, `${name} reference source digest`);
}

function flightDesktopPackage() {
  const hashLink = linuxRuntime === 'hl' || (expanded && !process.env.HAXEFLIXEL_LINUX_RUNTIME);
  const result = spawnSync(process.execPath, [path.join(repo, 'lime/tools/flight/flight-native.mjs'), '--flight', flight, ...(hashLink ? ['--hashlink'] : [])],
    { stdio: ['ignore', 'pipe', 'inherit'], encoding: 'utf8' });
  assert.equal(result.status, 0, 'lime-flight\'s tools could not provide Flight\'s desktop package (lime/tools/flight/flight-native.mjs)');
  return result.stdout.trim();
}

async function check(profile, testcase, target, runtime, host) {
  const { root, env, temporary } = setups[profile];
  const { demo } = testcase;
  const name = path.basename(demo);
  const route = expanded && target === 'linux' ? `${target}-${runtime}-${host}` : target;
  const project = path.join(root, route, name);
  mkdirSync(path.dirname(project), { recursive: true });
  cpSync(path.join(demos, demo), project, { recursive: true });
  if (target === 'linux' && testcase.flixelArtworkSteps) {
    const projectFile = path.join(project, 'Project.xml');
    const xml = readFileSync(projectFile, 'utf8');
    const entry = /(<app\b[^>]*\bmain=")Main(")/g;
    assert.equal([...xml.matchAll(entry)].length, 1, `Expected the pinned ${name} entry point`);
    writeFileSync(projectFile, xml.replace(entry, '$1FlxEffectSpriteArtwork$2'));
    cpSync(path.join(repo, 'test/display-smoke/flixel-artwork/FlxEffectSpriteArtwork.hx'), path.join(project, 'source/FlxEffectSpriteArtwork.hx'));
  }
  if (host === 'cairo') {
    const projectFile = path.join(project, 'Project.xml');
    const xml = readFileSync(projectFile, 'utf8');
    const window = /(<window\b[^>]*\bhardware=")true(")/g;
    assert.equal([...xml.matchAll(window)].length, 1, `Expected one explicit hardware window in ${demo}`);
    writeFileSync(projectFile, xml.replace(window, '$1false$2'));
  }
  const buildArgs = ['run', 'lime', 'build', target];
  if (target === 'linux' && runtime === 'hl') buildArgs.push('-hl');
  if (host === 'winit') buildArgs.push('-Dopenfl_flight_winit');
  // Where a stock crash is recorded, stock's build prints the thrown value's Haxe stack, which the record matches
  if (profile === 'reference' && stockFailureRecord(testcase, target, runtime)) buildArgs.push('-DHXCPP_STACK_TRACE', '-DHXCPP_STACK_LINE');
  const command = ['haxelib', ...buildArgs];
  const storage = path.join(project, 'gate-data');
  mkdirSync(storage, { recursive: true });
  const childEnv = { ...env, XDG_DATA_HOME: storage };
  writeFileSync(path.join(project, 'gate-command.txt'), command.join(' ') + '\n');
  const buildEnv = { ...childEnv, TMPDIR: temporary };
  let buildCommand = command;
  let buildTimeout = 900000;
  const nativeCpp = target === 'linux' && runtime === 'cpp';
  if (nativeCpp) {
    buildEnv.HXCPP_COMPILE_CACHE = cppCache;
    // hxcpp rebuilds shared static archives in place. Keep the cache locked
    // through the final executable link, which also reads those archives.
    const lock = path.join(cppCache, '.openfl-haxeflixel-build.lock');
    const lockWaitSeconds = 1800;
    const buildSeconds = buildTimeout / 1000;
    buildCommand = ['flock', '--exclusive', '--timeout', String(lockWaitSeconds), '--conflict-exit-code', '75', lock,
      'timeout', '--verbose', '--kill-after=5', String(buildSeconds), ...command];
    buildTimeout += (lockWaitSeconds + 10) * 1000;
  }
  const build = await run(buildCommand[0], buildCommand.slice(1), project, buildEnv, buildTimeout);
  writeFileSync(path.join(project, 'gate-build.log'), build.text);
  const base = { logDirectory: path.relative(output, project), command };
  if (build.code !== 0) {
    const result = /run\.(?:n|hxml)|run script|missing executable file/i.test(build.text)
      ? 'CLI unavailable' : 'build failure';
    const detail = nativeCpp && build.code === 75 ? 'Timed out waiting for the shared hxcpp cache'
      : buildFailure(build.text);
    return { ...base, result, detail };
  }
  const exportTarget = target === 'linux' && runtime === 'hl' ? 'hl' : target;
  const bin = path.join(project, 'export', exportTarget, 'bin');
  const executable = path.join(bin, testcase.executable ?? name);
  const frame = path.join(project, 'gate-frame.png');
  const before = frame.replace(/\.png$/, '-before.png');
  const profileFile = path.join(project, 'gate-profile.json');
  if (expanded) {
    const actions = testcase.actionsByRuntime?.[runtime] ?? testcase.actions;
    writeFileSync(profileFile, JSON.stringify({ ...testcase, actions }, null, 2) + '\n');
  }
  const app = existsSync(executable) ? [executable] : runtime === 'hl' ? [process.env.FLIGHT_HL_RUNTIME ?? 'hl', 'hlboot.dat'] : [executable];
  if (target === 'linux' && testcase.gamepad && profile === 'candidate') {
    const fixture = path.join(project, 'gate-gamepad.so');
    const library = path.join(bin, 'libflight_ffi.so');
    try {
      const headers = process.env.HAXEFLIXEL_SDL3_INCLUDE;
      if (!headers) throw new Error('Set HAXEFLIXEL_SDL3_INCLUDE to the SDL3 headers used to build the desktop SDK');
      const symbols = desktopSymbols && existsSync(desktopSymbols) ? ['--symbols', desktopSymbols] : [];
      runSetup('sh', [gamepadFixture, ...symbols, '--compile', fixture, library, path.resolve(headers)], project, childEnv);
    } catch (error) {
      return { ...base, result: 'setup failure', detail: error.message };
    }
    childEnv.OPENFL_GAMEPAD_FIXTURE_LIBRARY = library;
    childEnv.OPENFL_GAMEPAD_FIXTURE_ARTWORK = '1';
    childEnv.OPENFL_GAMEPAD_ARTWORK_TRIGGER = path.join(project, 'gate-gamepad-ready');
    childEnv.OPENFL_GAMEPAD_ARTWORK_PRESS = path.join(project, 'gate-gamepad-press');
    childEnv.HAXEFLIXEL_APP_PRELOAD = fixture;
  }
  const nativeArgs = expanded
    ? ['-a', '-s', '-screen 0 1280x960x24', process.execPath, artworkNative, profileFile, frame, ...app]
    : ['-a', native, executable];
  const launch = target === 'html5'
    ? await checkBrowser(bin, childEnv, name, expanded ? [profileFile, frame] : [])
    : await run('xvfb-run', nativeArgs, bin, childEnv, expanded ? 75000 : 45000);
  writeFileSync(path.join(project, 'gate-runtime.log'), launch.text);
  if (nativeCpp && launch.code === 0) {
    // The exported application, artwork, and compiler log remain available.
    rmSync(path.join(project, 'export', exportTarget, 'obj'), { recursive: true, force: true });
  }
  const capture = [frame, frame.replace(/\.png$/, '-failure.png')].find(existsSync);
  return { ...base, ...(expanded && capture ? { frame: capture } : {}), ...(expanded && existsSync(before) ? { before } : {}),
    result: launch.code === 0 ? 'PASS' : 'runtime failure',
    detail: launch.code === 0 ? 'Rendered demo artwork' : buildFailure(launch.text) };
}

function buildFailure(text) {
  const lines = text.replace(/\x1b\[[0-9;]*m/g, '').trim().split('\n');
  const diagnostics = lines.filter(line =>
    /Demo exception|Uncaught exception|Error:|Type not found|Unmatched patterns|does not define type|exceeded its .*timeout/.test(line) &&
    !/^\s*(at |throw new Error)/.test(line));
  return (diagnostics.length ? diagnostics : lines).slice(0, 4).join(' ');
}

async function checkBrowser(bin, env, name, artwork) {
  const mime = { '.html': 'text/html', '.js': 'application/javascript', '.mjs': 'application/javascript', '.json': 'application/json',
    '.css': 'text/css', '.png': 'image/png', '.woff': 'font/woff', '.wav': 'audio/wav', '.ogg': 'audio/ogg', '.mp3': 'audio/mpeg' };
  const server = createServer((request, response) => {
    try {
      const uri = new URL(request.url, 'http://127.0.0.1');
      const filename = path.resolve(bin, '.' + decodeURIComponent(uri.pathname));
      if (!filename.startsWith(bin + path.sep)) throw new Error('Outside app root');
      const contents = readFileSync(filename);
      response.setHeader('Content-Type', mime[path.extname(filename)] ?? 'application/octet-stream');
      response.end(contents);
    } catch {
      response.writeHead(404).end();
    }
  });
  server.listen(0, '127.0.0.1');
  try {
    await once(server, 'listening');
    return await run(process.execPath, [browser, `http://127.0.0.1:${server.address().port}/index.html`, '--haxeflixel', name, ...artwork], bin, env, 150000);
  } finally {
    server.close();
  }
}

function runSetup(command, args, cwd, env) {
  const result = spawnSync(command, args, { cwd, env, encoding: 'utf8' });
  if (result.status !== 0) throw new Error(result.error?.message || result.stderr || result.stdout || `${command} failed`);
}

function run(command, args, cwd, env, timeout) {
  return new Promise(resolve => {
    const child = spawn(command, args, { cwd, env, detached: true });
    let text = '';
    child.stdout.on('data', value => text += value);
    child.stderr.on('data', value => text += value);
    child.on('error', error => text += error.message + '\n');
    const timer = setTimeout(() => {
      text += `
${command} exceeded its ${timeout / 1000}s timeout.
`;
      if (!child.pid) return;
      try {
        process.kill(-child.pid, 'SIGKILL');
      } catch (error) {
        if (error.code !== 'ESRCH') throw error;
      }
    }, timeout);
    child.on('close', code => {
      clearTimeout(timer);
      resolve({ code, text });
    });
  });
}
