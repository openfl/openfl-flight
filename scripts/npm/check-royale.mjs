import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { copyFileSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { buildFlashAliasCompiler } from './royale-alias-compiler.mjs';
import { browserGLArgs } from '../../test/harness/browser-gl.mjs';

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
<script>
window.CLOSURE_NO_DEPS = true;
window.addEventListener("error", event => {
  document.body.dataset.error ||= event.error?.stack || event.message || "Failed to load " + event.target.src;
}, true);
</script>
<script src="./library/closure/goog/base.js"></script>
<script src="./openfl.min.js"></script>
<script src="./Main.js"></script>
<script>new Main(); document.body.dataset.result = "pass";</script>
`);
  const dom = run(process.env.CHROMIUM ?? 'chromium', [
    '--headless', ...browserGLArgs, '--user-data-dir=' + path.join(temp, 'chromium'), '--disable-background-networking',
    '--dump-dom', pathToFileURL(html).href,
  ]);
  assert.match(dom, /data-result="pass"/);
  console.log('PASS Royale SWC JSModule retention and minified OpenFL browser consumer');
  if (process.argv.includes('--flash-aliases')) {
    const probe = fileURLToPath(new URL('../../test/royale/flash-aliases/', import.meta.url));
    const output = path.join(temp, 'flash-probe');
    const libraries = path.join(sdk, 'frameworks/js/libs');
    const compiler = buildFlashAliasCompiler(sdk, java, path.join(temp, 'alias-compiler'));
    run(java, [...compiler(swc), '-load-config=' + path.join(sdk, 'frameworks/js-config.xml'), ...compiler.externs,
      '-external-library-path+=' + swc, '-compiler.targets=JS', '-debug=true', '-compiler.allow-import-aliases=true',
      '-keep-as3-metadata+=Inspect',
      ...['XMLJS.swc', 'CoreJS.swc'].map(filename => '-library-path+=' + path.join(libraries, filename)),
      '-source-path+=' + probe, '-output=' + output, path.join(probe, 'AliasIdentityProbe.as')]);
    const browser = path.join(output, 'bin/js-debug');
    const nonstrictOutput = path.join(temp, 'nonstrict-probe');
    run(java, [...compiler(swc, true), '-load-config=' + path.join(sdk, 'frameworks/js-config.xml'),
      ...compiler.externs, '-external-library-path+=' + swc, '-compiler.targets=JS',
      '-compiler.strict=false', '-debug=true', '-output=' + nonstrictOutput, path.join(probe, 'NonStrictLookupProbe.as')]);
    copyFileSync(path.join(nonstrictOutput, 'bin/js-debug/NonStrictLookupProbe.js'), path.join(browser, 'NonStrictLookupProbe.js'));

    copyFileSync(path.join(npm, 'dist/openfl.min.js'), path.join(browser, 'openfl.min.js'));
    const probePage = path.join(browser, 'integration.html');
    writeFileSync(probePage, `<!doctype html><body>
<script>
window.CLOSURE_NO_DEPS = true;
window.addEventListener("error", event => {
  document.body.dataset.error ||= event.error?.stack || event.message || "Failed to load " + event.target.src;
}, true);
</script>
<script src="./library/closure/goog/base.js"></script>
<script src="./openfl.min.js"></script>
<script src="./org/apache/royale/utils/Language.js"></script>
<script src="./AliasSprite.js"></script>
<script src="./Namespace.js"></script>
<script src="./QName.js"></script>
<script src="./isXMLName.js"></script>
<script src="./XML.js"></script>
<script src="./XMLList.js"></script>
<script src="./org/apache/royale/debugging/assert.js"></script>
<script src="./org/apache/royale/debugging/assertType.js"></script>
<script src="./org/apache/royale/debugging/throwError.js"></script>
<script src="./org/apache/royale/language/toAttributeName.js"></script>
<script src="./openfl/royale/describeType.js"></script>
<script src="./reflection/RoyaleNamedProbe.js"></script>
<script src="./AccessorBase.js"></script>
<script src="./AccessorMiddle.js"></script>
<script src="./AccessorLeaf.js"></script>
<script src="./EmbeddedFontProbe.js"></script>
<script src="./EmbeddedAssetProbe.js"></script>
<script src="./NonStrictLookupProbe.js"></script>
<script src="./E4XIterationProbe.js"></script>
<script src="./DictionaryProbe.js"></script>
<script src="./AliasIdentityProbe.js"></script>
<script>
window.checkRoyaleReflection = ${process.argv.includes('--royale-reflection')};
window.finishAssetEmbedding = () => { document.body.dataset.embeddedAssets = "pass"; };
try {
  new openfl.display.Application().createWindow({width: 160, height: 100});
  window.verifyAliases = (a, b, sprite, stage) =>
    a instanceof openfl.geom.Point && b instanceof openfl.geom.Point && a.constructor === b.constructor &&
    sprite instanceof AliasSprite && sprite instanceof openfl.display.Sprite && stage instanceof openfl.display.Stage;
  window.createVectorProbeContext = () => new openfl.display3D.Context3D(openfl.Lib.current.stage);
  window.verifyVectorRegisters = context =>
    context.__vertexRegisters.length === 12 && context.__vertexRegisters.slice(8).join(",") === "1.25,-2.5,3.75,4.5" &&
    context.__fragmentRegisters.length === 20 && context.__fragmentRegisters.slice(12).join(",") === "1.25,-2.5,3.75,4.5,8,9,10,11";
  const frame = document.createElement("iframe");
  document.body.appendChild(frame);
  if (window.length === 0) throw new Error("Non-strict lookup probe requires an ambient browser length");
  const lookup = new NonStrictLookupProbe();
  let unresolved;
  try { lookup.readLength(); } catch (error) { unresolved = error; }
  if (!(unresolved instanceof ReferenceError)) throw new Error("Unresolved AS3 lookup captured window.length");
  lookup.length = 2;
  if (!lookup.readLength()) throw new Error("Non-strict lookup did not read its instance member");
  frame.remove();
  new DictionaryProbe();
  new AliasIdentityProbe();
  document.body.dataset.result = "pass";
} catch (error) { document.body.dataset.error ||= error.stack; }
</script>`);
    const browserProbe = fileURLToPath(new URL('../../test/display-smoke/check-browser.mjs', import.meta.url));
    console.log(run(process.execPath, [browserProbe, pathToFileURL(probePage).href, '--royale-font']).trim());
    console.log('PASS Royale Flash identity, numeric Vector interop, Error hierarchy, RegExp results, checked non-strict lookups and inherited accessors');
    checkOwnership(compiler, swc, libraries);
  }
} finally {
  rmSync(temp, { recursive: true, force: true, maxRetries: 5 });
}

function checkOwnership(compiler, swc, libraries) {
  const source = fileURLToPath(new URL('../../test/royale/ownership/', import.meta.url));
  for (const bridged of [false, true]) {
    const output = path.join(temp, bridged ? 'ownership-bridge' : 'ownership-javascript');
    run(java, [...compiler(swc, false, true, bridged), ...compiler.externs,
      '-load-config=' + path.join(sdk, 'frameworks/js-config.xml'),
      '-external-library-path+=' + swc, '-compiler.targets=JS', '-debug=true',
      ...['XMLJS.swc', 'CoreJS.swc'].map(filename => '-library-path+=' + path.join(libraries, filename)),
      '-source-path+=' + source, '-output=' + output, path.join(source, 'OwnPropertyProbe.as')]);
    const web = path.join(output, 'bin/js-debug');
    copyFileSync(path.join(npm, 'dist/openfl.min.js'), path.join(web, 'openfl.min.js'));
    const html = path.join(web, 'ownership.html');
    writeFileSync(html, `<!doctype html><body>
<script>window.CLOSURE_NO_DEPS = true;</script>
<script src="./library/closure/goog/base.js"></script>
<script src="./openfl.min.js"></script>
<script src="./OwnPropertyParent.js"></script>
<script src="./OwnPropertyProbe.js"></script>
<script>
OwnPropertyProbe.prototype.latePrototypeMethod = () => true;
document.body.dataset.ownership = new OwnPropertyProbe().observe().join(",");
</script>`);
    const dom = run(process.env.CHROMIUM ?? 'chromium', [
      '--headless', ...browserGLArgs, '--user-data-dir=' + path.join(output, 'chromium'), '--disable-background-networking',
      '--dump-dom', pathToFileURL(html).href,
    ]);
    const expected = [true, bridged, bridged, bridged, true, true, false, false, false, false, false].join(',');
    assert.ok(dom.includes(`data-ownership="${expected}"`), dom);
  }
  console.log('PASS paired Royale ownership checks in Chromium');
}

function run(command, args) {
  const result = spawnSync(command, args, { encoding: 'utf8', timeout: 60000 });
  if (result.error) throw result.error;
  if (result.status !== 0) throw new Error(result.stderr + result.stdout);
  return result.stdout;
}
