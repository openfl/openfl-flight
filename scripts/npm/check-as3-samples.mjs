import { spawn, spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { once } from 'node:events';
import { createServer } from 'node:http';
import { createRequire } from 'node:module';
import { copyFileSync, cpSync, existsSync, mkdirSync, mkdtempSync, rmSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { freemem, loadavg, totalmem } from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { buildFlashAliasCompiler } from './royale-alias-compiler.mjs';

const [samplesArg, generatorArg, npmArg, outputArg, ...options] = process.argv.slice(2);
const [samples, generator, npm, output] = [samplesArg, generatorArg, npmArg, outputArg]
  .map(filename => filename && path.resolve(filename));
const references = options.filter(option => option.startsWith('--reference='));
if (references.length > 1 || references[0] === '--reference=') throw new Error('Pass one --reference=<OpenFL 9.5.2 package>');
const reference = references.length ? path.resolve(references[0].slice('--reference='.length)) : null;
const starlingArchive = archiveOption('--starling');
const starlingExercise = options.includes('--starling-exercise');
if (starlingExercise && !starlingArchive) throw new Error('--starling-exercise requires --starling');
const flixelArchive = archiveOption('--flixel');
const modeArchive = archiveOption('--flixel-mode');
if (!!flixelArchive !== !!modeArchive) throw new Error('Pass both --flixel=<framework archive> and --flixel-mode=<Mode archive>');
const flashAliases = options.includes('--flash-aliases');
const modeNonstrict = options.includes('--mode-nonstrict');
const modeStrict = options.includes('--mode-strict');
if (modeNonstrict && modeStrict) throw new Error('Use one AS3 Mode strictness option');
if ((modeNonstrict || modeStrict) && !flixelArchive) throw new Error('Mode strictness options require the Mode archive');
if (flashAliases && !starlingArchive && !flixelArchive) throw new Error('--flash-aliases requires --starling or --flixel');
const selected = options.filter(option => !['--reference=', '--starling=', '--flixel=', '--flixel-mode='].some(flag => option.startsWith(flag))
  && !['--flash-aliases', '--mode-nonstrict', '--mode-strict', '--starling-exercise'].includes(option));
if (reference) {
  const { name, version } = JSON.parse(readFileSync(path.join(reference, 'package.json'), 'utf8'));
  if (name !== 'openfl' || version !== '9.5.2') throw new Error('Expected the OpenFL 9.5.2 npm reference');
}
const sdk = process.env.ROYALE_HOME;
if (!sdk || !output) throw new Error('Set ROYALE_HOME and pass <samples checkout> <generator checkout> <npm package> <output dir>');
const royaleLibraries = ['XMLJS.swc', 'CoreJS.swc'].map(filename => path.join(sdk, 'frameworks/js/libs', filename));
const swfSamples = new Map([
  ['demos/NyanCat', ['assets/library.swf', 'assets/library.bundle']],
  ['features/display/UsingSWFAssets', ['assets/layout.swf', 'layout.bundle']],
]);
const java = process.env.JAVA_HOME ? path.join(process.env.JAVA_HOME, 'bin/java') : 'java';
const browserProbe = fileURLToPath(new URL('../../test/display-smoke/check-browser.mjs', import.meta.url));
const template = path.join(generator, 'generators/app/templates/as3');
const starlingName = 'starling/v2.8';
const flixelName = 'flixel/mode';
const externalDemos = new Set([starlingName, flixelName]);
const available = readdirSync(samples, { recursive: true, withFileTypes: true })
  .filter(entry => entry.name === 'asconfig.json' && entry.isFile())
  .map(entry => [path.relative(samples, entry.parentPath), entry.parentPath]);
available.push(['generator-openfl/as3', template]);
mkdirSync(output, { recursive: true });
let starlingSource;
if (starlingArchive) {
  const pin = JSON.parse(readFileSync(new URL('../../test/harness/starling-2.8-source.json', import.meta.url)));
  starlingSource = unpackPinned(starlingArchive, pin, 'starling');
  available.push([starlingName, path.join(starlingSource, 'samples/demo_web')]);
}
let flixelSource;
if (flixelArchive) {
  const pins = JSON.parse(readFileSync(new URL('../../test/harness/vendored-sources.json', import.meta.url)));
  flixelSource = unpackPinned(flixelArchive, pins['as3-flixel'], 'flixel');
  available.push([flixelName, unpackPinned(modeArchive, pins['as3-flixel-mode'], 'mode')]);
}

function archiveOption(flag) {
  const matching = options.filter(option => option.startsWith(flag + '='));
  if (matching.length > 1 || matching[0] === flag + '=') throw new Error(`Pass one ${flag}=<archive>`);
  return matching.length ? path.resolve(matching[0].slice(flag.length + 1)) : null;
}

function unpackPinned(archive, pin, label) {
  if (createHash('sha256').update(readFileSync(archive)).digest('hex') !== pin.sha256) {
    throw new Error(`${label} archive does not match the pinned checksum`);
  }
  const source = mkdtempSync(path.join(output, `.${label}-source-`));
  const unpack = spawnSync('tar', ['-xzf', archive, '--strip-components=1', '-C', source], { encoding: 'utf8' });
  if (unpack.status !== 0) throw new Error(unpack.error?.message || unpack.stderr || `${label} extraction failed`);
  return source;
}
const selection = new Set(selected);
if (starlingExercise && selection.size && !selection.has(starlingName))
  throw new Error('--starling-exercise requires the Starling entry to be selected');
const projects = selection.size ? available.filter(([name]) => selection.has(name)) : available;
if (selection.size && projects.length !== selection.size) {
  throw new Error(`Unknown AS3 sample: ${selected.filter(name => !projects.some(([project]) => name === project)).join(', ')}`);
}
projects.sort(([left], [right]) => left.localeCompare(right));
const flashCompiler = flashAliases && projects.some(([name]) => externalDemos.has(name))
  ? buildFlashAliasCompiler(sdk, java, mkdtempSync(path.join(output, '.royale-aliases-')))
  : null;
const results = new Array(projects.length);
let next = 0;
await Promise.all(Array.from({ length: 4 }, async () => {
  while (next < projects.length) {
    const index = next++;
    const candidate = await check(...projects[index], npm, output);
    if (reference) {
      const { result, detail } = await check(...projects[index], reference, path.join(output, 'reference'));
      candidate.reference = { result, detail };
    }
    results[index] = candidate;
  }
}));
writeFileSync(path.join(output, 'result.json'), JSON.stringify(results, null, 2) + '\n');
for (const result of results) console.log(result.result, result.name, result.detail);
const countPassed = entries => entries.filter(entry => entry.result === 'PASS').length;
console.log(`Flight AS3 acceptance: ${countPassed(results)}/${results.length} passed`);
if (reference)
  console.log(`Reference AS3 acceptance: ${countPassed(results.map(entry => entry.reference))}/${results.length} passed`);
if (results.some(result => result.result !== 'PASS')) process.exitCode = 1;
if (starlingExercise) {
  const exercisePath = path.join(output, starlingName, 'exercise/result.json');
  const exercise = existsSync(exercisePath) && JSON.parse(readFileSync(exercisePath, 'utf8'));
  console.log(`Starling visual and scene exercise: ${exercise?.pass ? 'PASS' : 'FAIL'}`);
  if (!exercise?.pass) process.exitCode = 1;
}

async function check(name, project, packageRoot, output) {
  const swc = path.join(packageRoot, 'dist/openfl.swc');
  const starling = name === starlingName;
  const flixel = name === flixelName;
  const external = externalDemos.has(name);
  const config = flixel ? null : JSON.parse(readFileSync(path.join(project, 'asconfig.json')));
  const directory = path.join(output, name);
  mkdirSync(directory, { recursive: true });
  const htmlTemplate = path.join(directory, 'template.html');
  let markup = readFileSync(external ? path.join(template, 'template.html') : path.join(project, config.compilerOptions['html-template']), 'utf8');
  const traceStarling = starling && process.env.OPENFL_TRACE_STARLING === '1';
  if (traceStarling) {
    markup = markup.replace(/<head>/i, '<head><script src="./trace-starling.js"></script>');
  }
  if (external) {
    const attributes = { width: starling ? 320 : 640, height: 480, background: starling ? 0x222222 : 0 };
    if (starling) attributes.frameRate = 60;
    markup = markup.replace('${body}', `<script>
new openfl.display.Application().createWindow(${JSON.stringify(attributes)});
${traceStarling ? "traceOpenFLStarling(openfl.Lib.current.stage);" : ""}
openfl.Lib.current.addChild(new ${starling ? 'Demo_Web' : 'Mode'}());
</script>`);
  }
  writeFileSync(htmlTemplate, markup.replace('<%= name %>', 'OpenFL').replace(/<head>/i, `<head><script>
window.addEventListener("error", event => {
  if (event.message) reportOpenFLError(event.error || event.message);
  else if (event.target instanceof HTMLScriptElement)
    document.documentElement.dataset.openflError ||= "Failed to load script " + new URL(event.target.src).pathname;
}, true);
window.addEventListener("unhandledrejection", event => reportOpenFLError(event.reason));
function reportOpenFLError(error) {
  document.documentElement.dataset.openflError ||= String(error);
  if (error?.stack) document.documentElement.dataset.openflStack ||= error.stack.split("\\n").slice(0, 8).join("\\n");
}
</script>`));
  const resolveDependency = createRequire(path.join(project, 'asconfig.json')).resolve;
  const resolveSampleDependency = createRequire(path.join(samples, 'package.json')).resolve;
  let libraries;
  try {
    libraries = external ? [swc] : config.compilerOptions['external-library-path'].map(entry => {
      if (entry === 'node_modules/openfl/dist/openfl.swc') return swc;
      return entry.startsWith('node_modules/') ? resolveDependency(entry.slice('node_modules/'.length)) : path.resolve(project, entry);
    });
  } catch (error) {
    if (error.code !== 'MODULE_NOT_FOUND') throw error;
    return { name, result: 'dependency missing', detail: error.message.split('\n')[0] };
  }
  const sources = flixel ? [path.join(project, 'src'), flixelSource]
    : config.compilerOptions['source-path'].map(source => path.join(project, source));
  // The upstream project uses a SWF frame preloader. Compile its documented standalone demo entry.
  const mainClass = starling ? 'Demo_Web' : flixel ? 'Mode' : config.mainClass.replaceAll('.', '/');
  const main = path.join(sources[0], mainClass + '.as');
  const compilerOptions = external ? ['-js-getter-prefix=get_', '-js-setter-prefix=set_'] : config.additionalOptions;
  if (starling && flashAliases) compilerOptions.push('-keep-as3-metadata+=Embed');
  const nonstrict = flixel && !modeStrict;
  if (nonstrict) compilerOptions.push('-compiler.strict=false');
  const launcher = external && flashCompiler ? flashCompiler(path.join(npm, 'dist/openfl.swc'), nonstrict, packageRoot === npm) : ['-jar', path.join(sdk, 'js/lib/mxmlc.jar')];
  const externs = external && flashCompiler ? flashCompiler.externs : [];
  const compileArgs = [...launcher,
    '-load-config=' + path.join(sdk, 'frameworks/js-config.xml'), '-compiler.targets=JS',
    '-output=' + directory, '-html-template=' + htmlTemplate, '-debug=true',
    ...royaleLibraries.map(filename => '-library-path+=' + filename),
    ...externs, ...libraries.map(filename => '-external-library-path+=' + filename),
    ...sources.map(source => '-source-path+=' + source), ...compilerOptions, main];
  const start = starling ? compileHostState() : null;
  const compiler = await run(java, compileArgs, project);
  const failure = starling && compiler.code !== 0 ? starlingCompileFailure(compiler, compileArgs, start) : '';
  writeFileSync(path.join(directory, 'compile.log'), compiler.text + failure);
  if (compiler.code !== 0) {
    const errors = [...new Set(compiler.text.split('\n').map(line => line.match(/(?:Error|error):\s*(.+)/)?.[1]).filter(Boolean))];
    const unresolved = [...new Set(Array.from(compiler.text.matchAll(/Definition (flash\.[\w.]+) could not be found/g), match => match[1]))];
    const detail = external && unresolved.length
      ? `Royale could not resolve ${unresolved.length} Flash definitions, including ${unresolved.sort().slice(0, 6).join(', ')}. See compile.log.`
      : errors.join(' | ') || `Compiler exit ${compiler.code ?? 'none'}, signal ${compiler.signal ?? 'none'}${compiler.timedOut ? ' (deadline exceeded)' : ''}. See compile.log.`;
    return { name, result: 'compile failure', detail };
  }
  const web = path.join(directory, 'bin/js-debug');
  if (traceStarling) {
    copyFileSync(fileURLToPath(new URL('../../test/display-smoke/trace-starling.js', import.meta.url)),
      path.join(web, 'trace-starling.js'));
  }
  copyFileSync(path.join(packageRoot, 'dist/openfl.min.js'), path.join(web, 'openfl.min.js'));
  for (const [filename, specifier] of Object.entries({
    'pako.min.js': 'pako/dist/pako.min.js',
    'howler.min.js': 'howler/dist/howler.min.js',
    'actuate.min.js': 'actuate/dist/actuate.min.js',
  })) {
    if (markup.includes(filename)) copyFileSync(resolveSampleDependency(specifier), path.join(web, filename));
  }
  for (const entry of readdirSync(project, { withFileTypes: true })) {
    if (entry.isDirectory() && /^(assets?|images?|sounds?|fonts?)$/i.test(entry.name)) {
      cpSync(path.join(project, entry.name), path.join(web, entry.name), { recursive: true });
    }
  }
  for (const source of sources) {
    cpSync(source, web, {
      recursive: true,
      filter: filename => !filename.endsWith('.as'),
    });
  }
  const swf = swfSamples.get(name);
  if (swf) {
    const [input, destination] = swf;
    const bundle = path.join(web, destination);
    rmSync(bundle, { recursive: true, force: true });
    mkdirSync(path.dirname(bundle), { recursive: true });
    const env = { ...process.env, NODE_PATH: [path.join(samples, 'node_modules'), process.env.NODE_PATH].filter(Boolean).join(path.delimiter) };
    const exporter = await run(process.execPath, [path.join(packageRoot, 'bin/openfl.js'), 'process', path.join(project, input), bundle], project, env);
    writeFileSync(path.join(directory, 'swf-build.log'), exporter.text);
    if (exporter.code !== 0 || !existsSync(path.join(bundle, 'library.json'))) {
      return { name, result: 'asset build failure', detail: 'OpenFL SWF exporter did not generate the bundle. See swf-build.log.' };
    }
  }
  let exerciseOutput;
  if (starling && starlingExercise && packageRoot === npm) {
    const expected = path.join(web, 'starling-expected');
    mkdirSync(expected, { recursive: true });
    for (const asset of ['textures/1x/background.jpg', 'textures/1x/atlas.png', 'textures/1x/atlas.xml',
      'fonts/1x/desyrel.fnt', 'fonts/1x/desyrel.png']) {
      copyFileSync(path.join(starlingSource, 'samples/demo_mobile/assets', asset), path.join(expected, path.basename(asset)));
    }
    exerciseOutput = path.join(directory, 'exercise');
  }
  const browser = await checkBrowser(web, project, swf || external ? name : null, exerciseOutput);
  writeFileSync(path.join(directory, 'browser.log'), browser.text);
  const serializedStartup = browser.text.match(/^OPENFL_AS3_RESULT (.+)$/m)?.[1];
  const startup = serializedStartup && JSON.parse(serializedStartup);
  if (browser.code !== 0 || startup?.error || browser.missingBundle || !startup?.canvas) {
    const probeError = browser.text.match(/^Error: (.+)$/m)?.[1];
    const detail = startup?.stack || startup?.error || browser.missingBundle || probeError ||
      (browser.code === null ? 'Chromium timed out before canvas startup' : 'Chromium did not initialize the OpenFL canvas. See browser.log.');
    return { name, result: 'browser failure', detail };
  }
  return { name, result: 'PASS', detail: starling ? 'Royale build and Chromium Starling main menu after asset loading'
    : flixel ? 'Royale build and Chromium Flixel state creation'
    : swf ? 'Royale build and Chromium SWFLite asset display' : 'Royale build and Chromium canvas startup' };
}

async function checkBrowser(web, project, swfSample, exerciseOutput) {
  const contentTypes = { '.html': 'text/html', '.js': 'application/javascript', '.css': 'text/css',
    '.png': 'image/png', '.jpg': 'image/jpeg', '.json': 'application/json', '.woff': 'font/woff' };
  let missingBundle;
  const server = createServer((request, response) => {
    try {
      const uri = new URL(request.url, 'http://127.0.0.1');
      const filename = path.resolve(web, '.' + decodeURIComponent(uri.pathname));
      if (!filename.startsWith(web + path.sep)) {
        response.writeHead(404).end();
        return;
      }
      const contents = readFileSync(filename);
      response.writeHead(200, { 'Content-Type': contentTypes[path.extname(filename)] ?? 'application/octet-stream',
        'Content-Length': contents.length }).end(contents);
    } catch {
      if (/\.bundle(?:\/library\.json)?(?:[?#]|$)/.test(request.url)) missingBundle = `Missing asset bundle manifest ${request.url} (HTTP 404)`;
      response.writeHead(404).end();
    }
  });
  server.listen(0, '127.0.0.1');
  try {
    await once(server, 'listening');
    const url = `http://127.0.0.1:${server.address().port}/index.html`;
    const browser = await run(process.execPath, [browserProbe, url, '--as3-startup', ...(swfSample ? [swfSample] : [])],
      project, exerciseOutput ? { ...process.env, OPENFL_STARLING_EXERCISE_OUTPUT: exerciseOutput } : process.env,
      exerciseOutput ? 360000 : 120000);
    return { ...browser, missingBundle };
  } finally {
    server.close();
  }
}

function compileHostState() {
  const processes = spawnSync('ps', ['-eo', 'pid,ppid,comm'], { encoding: 'utf8', timeout: 2000 });
  return {
    time: new Date().toISOString(),
    freeMiB: Math.round(freemem() / 1048576),
    totalMiB: Math.round(totalmem() / 1048576),
    load: loadavg(),
    relevantProcesses: (processes.stdout ?? '').split('\n')
      .filter(line => /\b(?:java|node|haxe|hl|cc1plus|Xvfb|chromium|LimeNativeGLSmoke|FlxInvaders|Mode)\b/i.test(line))
      .slice(0, 80),
    processListStatus: processes.status,
  };
}

function starlingCompileFailure(compiler, args, start) {
  const end = compileHostState();
  const heapFlag = /^-(?:Xm[sx]\S+|XX:(?:InitialHeapSize|MaxHeapSize|InitialRAMPercentage|MaxRAMPercentage|MinRAMPercentage)=\S+)$/;
  const heapArgs = args.filter(arg => heapFlag.test(arg));
  const envHeapArgs = ['JAVA_TOOL_OPTIONS', 'JDK_JAVA_OPTIONS', '_JAVA_OPTIONS']
    .flatMap(name => (process.env[name] ?? '').split(/\s+/).filter(arg => heapFlag.test(arg)).map(arg => `${name}: ${arg}`));
  const jvm = spawnSync(java, [...heapArgs, '-XX:+PrintFlagsFinal', '-version'], { encoding: 'utf8', timeout: 5000 });
  const heap = (jvm.stdout ?? '').split('\n')
    .filter(line => /\b(?:InitialHeapSize|MaxHeapSize|InitialRAMPercentage|MaxRAMPercentage|MinRAMPercentage)\s*[:=]/.test(line))
    .map(line => line.trim());
  const since = start.time.slice(0, 19).replace('T', ' ');
  const kernel = spawnSync('dmesg', ['--since', since], {
    encoding: 'utf8', timeout: 2000, env: { ...process.env, TZ: 'UTC' },
  });
  const oom = (kernel.stdout ?? '').split('\n').filter(line => /oom.kill|out of memory|killed process/i.test(line));
  return '\nStarling compiler failure diagnostics\n' + JSON.stringify({
    code: compiler.code, signal: compiler.signal, timedOut: compiler.timedOut,
    heapArgs, envHeapArgs, heap, jvmFlagStatus: jvm.status, start, end,
    oom: kernel.status === 0 ? oom : `dmesg unavailable (exit ${kernel.status ?? 'none'})`,
  }, null, 2) + '\n';
}

function run(command, args, cwd, env = process.env, timeoutMs = 60000) {
  return new Promise((resolve, reject) => {
    const child = spawn(command, args, { cwd, env });
    let text = '';
    child.stdout.on('data', data => text += data);
    child.stderr.on('data', data => text += data);
    let timedOut = false;
    const timeout = setTimeout(() => {
      timedOut = child.kill('SIGKILL');
    }, timeoutMs);
    child.on('error', reject);
    child.on('close', (code, signal) => {
      clearTimeout(timeout);
      resolve({ code, signal, timedOut, text });
    });
  });
}
