import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { mkdtempSync, readFileSync, rmSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import vm from 'node:vm';
import { fileURLToPath } from 'node:url';
import { buildFlashAliasCompiler } from './royale-alias-compiler.mjs';

const sdk = process.env.ROYALE_HOME;
const packagePath = process.argv[2];
if (!sdk || !packagePath) throw new Error('Set ROYALE_HOME and supply the built npm package');
const java = process.env.JAVA_HOME ? path.join(process.env.JAVA_HOME, 'bin/java') : 'java';
const npm = path.resolve(packagePath);
const source = fileURLToPath(new URL('../../test/royale/rest-arguments/RestArgumentsProbe.as', import.meta.url));
const temp = mkdtempSync(path.join(os.tmpdir(), 'openfl-royale-rest-'));
try {
  const swc = path.join(npm, 'dist/openfl.swc');
  const output = path.join(temp, 'probe');
  const compiler = buildFlashAliasCompiler(sdk, java, path.join(temp, 'compiler'));
  const libs = path.join(sdk, 'frameworks/js/libs');
  execFileSync(java, [...compiler(swc), ...compiler.externs,
    '-load-config=' + path.join(sdk, 'frameworks/js-config.xml'),
    '-external-library-path+=' + swc, '-compiler.targets=JS', '-debug=true', '-compiler.allow-import-aliases=true',
    ...['XMLJS.swc', 'CoreJS.swc'].map(name => '-library-path+=' + path.join(libs, name)),
    '-output=' + output, source], { stdio: 'inherit', timeout: 60000 });

  const browser = path.join(output, 'bin/js-debug');
  const intervals = new Set();
  let watchdog;
  try {
    await new Promise((resolve, reject) => {
      watchdog = setTimeout(() => reject(new Error('The compiled Royale timer listeners did not finish')), 3000);
      const context = vm.createContext({
        CLOSURE_NO_DEPS: true,
        console,
        setInterval(callback, delay) {
          const timer = setInterval(() => {
            try { callback(); } catch (error) { reject(error); }
          }, delay);
          intervals.add(timer);
          return timer;
        },
        clearInterval(timer) { intervals.delete(timer); clearInterval(timer); },
      });
      const load = filename => vm.runInContext(readFileSync(filename, 'utf8'), context, { filename });
      load(path.join(browser, 'library/closure/goog/base.js'));
      load(path.join(npm, 'dist/openfl.min.js'));
      load(path.join(browser, 'org/apache/royale/utils/Language.js'));
      context.window = context;
      context.document = { createElement: () => ({ setAttribute() {}, addEventListener() {} }) };
      const { openfl } = context;
      const frames = new Map();
      const application = new openfl.display.Application();
      const element = {};
      application.window = { __attributes: { element } };
      const host = {
        element,
        echo(...args) { return [this, ...args]; },
        attachTimeline(clip) {
          clip.attachTimeline({
            __attachMovieClip() {},
            __play() {},
            __addFrameScript(index, callback) {
              if (callback == null) frames.delete(index);
              else frames.set(index, callback);
            },
          });
        },
        runFrameScripts() { for (const script of frames.values()) script(); },
        attachVideo(stream) { stream.__video.play = () => { host.playedURL = stream.__video.src; }; },
        observeSharedObject(shared) {
          const send = shared.__send;
          shared.__send = function(args) {
            host.sharedObjectArguments = args;
            return send.call(this, args);
          };
        },
        done: resolve,
      };
      context.restProbeHost = host;
      load(path.join(browser, 'RestArgumentsProbe.js'));
      vm.runInContext('new RestArgumentsProbe(restProbeHost);', context);
      assert.equal(host.playedURL, 'rest-probe.mp4');
    });
  } finally {
    clearTimeout(watchdog);
    for (const timer of intervals) clearInterval(timer);
  }
  console.log('PASS compiled Royale rest arguments against the minified OpenFL runtime');
} finally {
  rmSync(temp, { recursive: true, force: true, maxRetries: 5 });
}
