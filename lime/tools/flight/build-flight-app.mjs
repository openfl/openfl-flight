import { spawnSync } from 'node:child_process';
import { cpSync, existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { flightPackageVersion } from './flight-pin.mjs';
import { hashLinkRuntime, runtimeFiles } from './hashlink-runtime.mjs';
import { prepareFlightRuntimeMacro } from './stage-flight-runtime-file.mjs';

const [target, packagePath, sourcePath, main, outputPath, assetsPath, projectHxml, frontend = 'openfl'] = process.argv.slice(2);
if (!['web', 'hl', 'cpp'].includes(target) || !packagePath || !sourcePath || !main || !outputPath) {
  throw new Error('Usage: node lime/tools/flight/build-flight-app.mjs <web|hl|cpp> <extracted Flight package> <source dir> <Main> <output dir> [assets dir] [project HXML] [openfl|lime]');
}
// The lime frontend builds Lime or stock OpenFL over lime-flight without openfl-flight's sources.
if (!['openfl', 'lime'].includes(frontend)) throw new Error(`Unknown frontend ${frontend}`);
// lime-flight's root (lime/ in the openfl-flight repository).
const root = path.resolve(import.meta.dirname, '../..');
// The OpenFL frontend's sources: OPENFL_FLIGHT_ROOT, the openfl/ library beside lime/, or the openfl haxelib when it is
// openfl-flight's (its haxelib name is openfl, version 9.5.2, as the library it provides).
function openflSource() {
  const sibling = path.join(root, '../openfl');
  if (process.env.OPENFL_FLIGHT_ROOT) return path.join(path.resolve(process.env.OPENFL_FLIGHT_ROOT), 'src');
  if (existsSync(path.join(sibling, 'haxelib.json'))) return path.join(sibling, 'src');
  const result = spawnSync('haxelib', ['libpath', 'openfl'], { encoding: 'utf8' });
  const library = result.status === 0 ? result.stdout.trim() : null;
  const manifest = library && existsSync(path.join(library, 'haxelib.json')) ? JSON.parse(readFileSync(path.join(library, 'haxelib.json'), 'utf8')) : null;
  if (!manifest?.url?.includes('flighthq/openfl-flight')) {
    throw new Error('Cannot locate openfl-flight: set OPENFL_FLIGHT_ROOT or run haxelib dev openfl <openfl-flight>/openfl');
  }
  return path.join(library, 'src');
}
const flight = path.resolve(packagePath);
const output = path.resolve(outputPath);
const manifest = JSON.parse(readFileSync(path.join(flight, 'haxelib.json'), 'utf8'));
if (manifest.name !== 'flight' || manifest.version !== flightPackageVersion) {
  throw new Error(`${flight} is ${manifest.name} ${manifest.version}; use the package node lime/tools/flight/flight-native.mjs prints (flight ${flightPackageVersion})`);
}
const provenance = JSON.parse(readFileSync(path.join(flight, 'generated/externs/provenance.json'), 'utf8'));
if (target !== 'web' && !provenance.source?.patches?.some(patch => patch.path === 'patches/flight/openfl-desktop.patch')) {
  throw new Error(`${flight} is a standard Flight package; native builds use lime-flight's own, which node lime/tools/flight/flight-native.mjs prints (and builds when missing)`);
}

// lime-flight as -lib lime gives it, and so as openfl-flight's haxelib, which depends on lime, has it: the lime define,
// with lime's version, and lime's extraParams.hxml
// lime's extraParams.hxml, and the tools define lime's command-line tools set (Assets reads it). The tools' project
// HXML has them already, as lime's tools write a haxelib's into it
const limeVersion = JSON.parse(readFileSync(path.join(root, 'haxelib.json'), 'utf8')).version;
const projectHasLime = projectHxml != null && projectHxml !== '' && /(^|\n)\s*-D\s+lime=/u.test(readFileSync(path.resolve(projectHxml), 'utf8'));
const args = [
  ...(projectHxml ? [path.resolve(projectHxml)] : []),
  ...(frontend === 'openfl' ? ['-cp', openflSource(), '-D', 'openfl=9.6.0'] : []),
  '-cp', path.join(root, 'src'), ...(projectHasLime ? [] : ['-D', `lime=${limeVersion}`, '-D', `tools=${limeVersion}`, path.join(root, 'extraParams.hxml')]),
  '-cp', path.resolve(sourcePath), '-cp', path.join(flight, 'lib'),
  '--macro', 'flight_hx.Package.configure()', '-D', `flight=${flightPackageVersion}`,
  '-main', main, '-dce', 'full',
];
mkdirSync(output, { recursive: true });
const compilerDirectory = mkdtempSync(path.join(os.tmpdir(), 'openfl-app-'));
try {
  if (target === 'web') {
    const entry = path.join(compilerDirectory, 'entry.mjs');
    if (projectHxml || frontend === 'lime') args.push('-cp', path.join(flight, 'tools/esm'));
    args.push('-D', 'html5', '-D', 'flight_esm');
    if (frontend === 'openfl') args.push('--macro', 'openfl.utils._internal.ExtraParamsMacro.configureFlightWeb()');
    args.push('--macro', 'lime._internal.flight.FlightEsmGenerator.configure()', '-js', entry);
    run(process.env.HAXE_COMMAND ?? 'haxe', args, projectHxml ? process.cwd() : compilerDirectory);
    run(process.execPath, [path.join(root, 'tools/flight/bundle-flight-html5.mjs'), entry, path.join(output, 'app.mjs')], compilerDirectory);
    writeFileSync(path.join(output, 'index.html'), '<!doctype html>\n<meta charset="utf-8">\n<title>OpenFL app</title>\n<body><script type="module" src="./app.mjs"></script></body>\n');
  } else {
    // The platform define lime's tools set for the target (HXProject), which Lime's own code reads (System.openFile)
    const platformDefine = process.platform === 'win32' ? 'windows' : process.platform === 'darwin' ? 'mac' : 'linux';
    args.push('-D', 'desktop', '-D', platformDefine, '-D', 'openfl_flight_native_host');
    prepareFlightRuntimeMacro(flight, compilerDirectory);
    args.push('-cp', compilerDirectory);
    // The desktop capabilities come from the one detector (lime._internal.flight.DesktopDefines), which openfl-flight's
    // macro, also used by the haxelib, adds OpenFL's defines to.
    args.push('--macro', frontend === 'openfl' ? 'openfl.utils._internal.ExtraParamsMacro.configureFlightDesktop()'
      : 'lime._internal.flight.DesktopDefines.configure()');
    // HashLink's fmt library beside an application that binds it (lime._internal.flight.HashLinkFormat)
    if (target === 'hl') args.push('--macro', 'lime._internal.flight.HashLinkFormat.configure()');
    // The HashLink version the runtime beside the application is (lime/native/hashlink), as Lime sets it for its own
    if (target === 'hl' && !args.some(arg => /^hl-ver(=|$)/u.test(arg))) args.push('-D', 'hl-ver=1.16.0');
    args.push(...(target === 'hl' ? ['-hl', path.join(output, 'app.hl')] : ['-cpp', output]));
    const env = {
      ...process.env,
      // Internal: the staging script the copied deployment macro runs (prepareFlightRuntimeMacro)
      FLIGHTHOST_STAGE_RUNTIME: path.join(root, 'tools/flight/stage-flight-runtime-file.mjs'),
    };
    run(process.env.HAXE_COMMAND ?? 'haxe', args, projectHxml ? process.cwd() : compilerDirectory, env);
    // HashLink's runtime beside the application (hl, libhl and its libraries), built once from lime/native/hashlink,
    // so ./hl app.hl runs it with no HashLink installed
    if (target === 'hl') {
      const runtime = await hashLinkRuntime();
      for (const name of readdirSync(runtime).filter(name => runtimeFiles.includes(name) || name.endsWith('.hdll')))
        if (!existsSync(path.join(output, name))) cpSync(path.join(runtime, name), path.join(output, name));
    }
  }
  if (assetsPath) cpSync(path.resolve(assetsPath), path.join(output, 'assets'), { recursive: true });
} finally {
  rmSync(compilerDirectory, { recursive: true, force: true });
}

function run(command, arguments_, cwd, env = process.env) {
  const result = spawnSync(command, arguments_, { cwd, env, stdio: 'inherit' });
  if (result.error) throw result.error;
  if (result.status !== 0) throw new Error(`${command} failed (${result.status ?? result.signal})`);
}
