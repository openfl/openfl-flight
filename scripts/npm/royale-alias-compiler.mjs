import { spawnSync } from 'node:child_process';
import { copyFileSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const directory = fileURLToPath(new URL('./royale/', import.meta.url));

export function embedFlashAliases(swc) {
  run('python3', [path.join(directory, 'embed-aliases.py'), swc]);
}

export function buildFlashAliasCompiler(sdk, java, output) {
  const checkout = process.env.ROYALE_COMPILER_SOURCE ?? path.resolve(sdk, '../royale-compiler');
  const patches = ['flash-aliases.patch', 'embed-compatibility.patch', 'startup-compatibility.patch', 'reflection-metadata.patch', 'e4x-iteration.patch', 'dictionary-lowering.patch', 'namespace-uri.patch', 'own-property.patch'].map(filename => path.join(directory, filename));
  const working = path.join(output, 'source');
  const classes = path.join(output, 'classes');
  mkdirSync(working, { recursive: true });
  mkdirSync(classes, { recursive: true });
  const files = new Map();
  for (const patch of patches) {
    for (const [, filename] of readFileSync(patch, 'utf8').matchAll(/^--- a\/(.+)$/gm)) {
      const modulePath = filename.includes('/src/main/java/') ? filename : 'compiler/src/main/java/' + filename;
      files.set(filename, modulePath);
    }
  }
  for (const [filename, modulePath] of files) {
    const destination = path.join(working, filename);
    mkdirSync(path.dirname(destination), { recursive: true });
    writeFileSync(destination, readFileSync(path.join(checkout, modulePath), 'utf8').replaceAll('\r\n', '\n'));
  }
  run('git', ['init', '--quiet'], working);
  run('git', ['apply', ...patches], working);
  const aliases = path.join(working, 'OpenFLAliases.java');
  copyFileSync(path.join(directory, 'OpenFLAliases.java'), aliases);
  const dependencies = ['js/lib', 'lib'].flatMap(relative => {
    const root = path.join(sdk, relative);
    return readdirSync(root, { recursive: true }).filter(filename => filename.endsWith('.jar')).sort()
      .map(filename => path.join(root, filename));
  });
  const classpath = dependencies.join(path.delimiter);
  run(java, ['-m', 'jdk.compiler/com.sun.tools.javac.Main', '-source', '17', '-target', '17', '-Xlint:-options',
    '-classpath', classpath, '-d', classes, aliases, ...Array.from(files.keys(), filename => path.join(working, filename))]);
  const stockExterns = path.join(output, 'js-externs.swc');
  const flashExterns = path.join(output, 'flash-externs.swc');
  run('python3', [path.join(directory, 'strip-regexp-result.py'), path.join(sdk, 'js/libs/js.swc'), stockExterns]);
  run(java, ['-jar', path.join(sdk, 'js/lib/compc.jar'),
    '-load-config=' + path.join(sdk, 'frameworks/js-config.xml'),
    '-external-library-path=' + stockExterns,
    '-include-sources=' + path.join(directory, 'externs'), '-compiler.targets=SWF', '-output=' + flashExterns]);
  const launcher = (swc, checkedComparisons = false, dictionaryRuntime = true, ownPropertyRuntime = dictionaryRuntime) => ['-Dopenfl.alias.swc=' + swc,
    ...(checkedComparisons ? ['-Dopenfl.flash.checkedComparisons=true'] : []),
    ...(dictionaryRuntime ? ['-Dopenfl.dictionary.runtime=true'] : []),
    ...(ownPropertyRuntime ? ['-Dopenfl.as3.ownProperty=true'] : []), '-cp', [classes, classpath].join(path.delimiter),
    'org.apache.royale.compiler.clients.MXMLJSC', '-source-path+=' + path.join(directory, 'bridges')];
  launcher.externs = ['-external-library-path=' + stockExterns, '-external-library-path+=' + path.join(sdk, 'js/libs/GCL.swc'),
    '-external-library-path+=' + flashExterns];
  return launcher;
}

function run(command, args, cwd) {
  const result = spawnSync(command, args, { cwd, stdio: 'inherit' });
  if (result.error) throw result.error;
  if (result.status !== 0) throw new Error(`${command} failed with status ${result.status}`);
}
