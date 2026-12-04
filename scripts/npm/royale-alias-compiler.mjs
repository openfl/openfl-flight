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
  const source = path.join(checkout, 'compiler/src/main/java');
  const patch = path.join(directory, 'flash-aliases.patch');
  const working = path.join(output, 'source');
  const classes = path.join(output, 'classes');
  mkdirSync(working, { recursive: true });
  mkdirSync(classes, { recursive: true });
  const files = Array.from(readFileSync(patch, 'utf8').matchAll(/^--- a\/(.+)$/gm), match => match[1]);
  for (const filename of files) {
    const destination = path.join(working, filename);
    mkdirSync(path.dirname(destination), { recursive: true });
    writeFileSync(destination, readFileSync(path.join(source, filename), 'utf8').replaceAll('\r\n', '\n'));
  }
  run('git', ['init', '--quiet'], working);
  run('git', ['apply', patch], working);
  const aliases = path.join(working, 'OpenFLAliases.java');
  copyFileSync(path.join(directory, 'OpenFLAliases.java'), aliases);
  const dependencies = ['js/lib', 'lib'].flatMap(relative => {
    const root = path.join(sdk, relative);
    return readdirSync(root, { recursive: true }).filter(filename => filename.endsWith('.jar')).sort()
      .map(filename => path.join(root, filename));
  });
  const classpath = dependencies.join(path.delimiter);
  run(java, ['-m', 'jdk.compiler/com.sun.tools.javac.Main', '-source', '17', '-target', '17', '-Xlint:-options',
    '-classpath', classpath, '-d', classes, aliases, ...files.map(filename => path.join(working, filename))]);
  return swc => ['-Dopenfl.alias.swc=' + swc, '-cp', [classes, classpath].join(path.delimiter),
    'org.apache.royale.compiler.clients.MXMLJSC'];
}

function run(command, args, cwd) {
  const result = spawnSync(command, args, { cwd, stdio: 'inherit' });
  if (result.error) throw result.error;
  if (result.status !== 0) throw new Error(`${command} failed with status ${result.status}`);
}
