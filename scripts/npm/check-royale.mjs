import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { copyFileSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

const sdk = process.env.ROYALE_HOME;
const packagePath = process.argv[2];
if (!sdk || !packagePath) throw new Error('Set ROYALE_HOME and supply the built npm package');
const npm = path.resolve(packagePath);
const java = process.env.JAVA_HOME ? path.join(process.env.JAVA_HOME, 'bin/java') : 'java';
const temp = mkdtempSync(path.join(os.tmpdir(), 'openfl-royale-'));
try {
  const swc = path.join(npm, 'dist/openfl.swc');
  assert.match(run('unzip', ['-p', swc, 'catalog.xml']), /<metadata name="JSModule"\s*\//);
  const source = path.join(temp, 'Main.as');
  writeFileSync(source, `package {
  import openfl.net.ObjectEncoding;
  import openfl.utils.ByteArray;
  import openfl.utils.CompressionAlgorithm;
  public class Main {
    public function Main() {
      var bytes:ByteArray = new ByteArray();
      bytes.objectEncoding = ObjectEncoding.AMF3;
      bytes.writeObject({value: 52});
      bytes.compress(CompressionAlgorithm.LZMA);
      bytes.uncompress(CompressionAlgorithm.LZMA);
      if (bytes.position != 0 || bytes.readObject().value != 52) throw new Error("ByteArray round trip failed");
    }
  }
}`);
  run(java, ['-jar', path.join(sdk, 'js/lib/mxmlc.jar'),
    '-load-config=' + path.join(sdk, 'frameworks/js-config.xml'),
    '-external-library-path+=' + swc, '-compiler.targets=JS', '-debug=true',
    '-output=' + temp, source]);
  const web = path.join(temp, 'bin/js-debug');
  copyFileSync(path.join(npm, 'dist/openfl.min.js'), path.join(web, 'openfl.min.js'));
  const html = path.join(web, 'integration.html');
  writeFileSync(html, `<!doctype html><body>
<script>window.CLOSURE_NO_DEPS = true;</script>
<script src="./library/closure/goog/base.js"></script>
<script src="./openfl.min.js"></script>
<script src="./Main.js"></script>
<script>new Main(); document.body.dataset.result = "pass";</script>
`);
  const dom = run(process.env.CHROMIUM ?? 'chromium', [
    '--headless', '--user-data-dir=' + path.join(temp, 'chromium'), '--disable-background-networking',
    '--dump-dom', pathToFileURL(html).href,
  ]);
  assert.match(dom, /data-result="pass"/);
  console.log('PASS Royale SWC JSModule retention and minified OpenFL browser consumer');
} finally {
  rmSync(temp, { recursive: true, force: true, maxRetries: 5 });
}

function run(command, args) {
  const result = spawnSync(command, args, { encoding: 'utf8', timeout: 60000 });
  if (result.error) throw result.error;
  if (result.status !== 0) throw new Error(result.stderr + result.stdout);
  return result.stdout;
}
