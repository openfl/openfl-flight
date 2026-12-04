import { spawnSync } from 'node:child_process';
import path from 'node:path';
import { embedFlashAliases } from './royale-alias-compiler.mjs';

const sdk = process.env.ROYALE_HOME;
if (!sdk) throw new Error('Set ROYALE_HOME to the Apache Royale royale-asjs directory');
const root = path.resolve(process.argv[2] ?? 'build/npm/openfl');
const java = process.env.JAVA_HOME ? path.join(process.env.JAVA_HOME, 'bin/java') : 'java';
const swc = path.join(root, 'dist/openfl.swc');
const result = spawnSync(java, [
  '-jar', path.join(sdk, 'js/lib/compc.jar'),
  '-load-config=' + path.join(sdk, 'frameworks/js-config.xml'),
  '-keep-as3-metadata=JSModule',
  '-include-sources=' + path.join(root, 'lib'),
  '-compiler.targets=SWF,JS',
  '-warnings=false',
  '-allow-subclass-overrides=true',
  '-output=' + swc,
], { stdio: 'inherit' });
if (result.error) throw result.error;
if (result.status === 0) embedFlashAliases(swc);
process.exitCode = result.status ?? 1;
