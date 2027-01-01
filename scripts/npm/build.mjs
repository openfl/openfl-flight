import { brotliCompressSync, gzipSync } from 'node:zlib';
import { execFileSync, spawnSync } from 'node:child_process';
import { chmodSync, copyFileSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, realpathSync, rmSync, symlinkSync, writeFileSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { withHaxeRuntime } from '../../lime/tools/flight/flight-esm-runtime.mjs';
import { createOpenflFlightBundler } from '../../lime/tools/flight/flight-web-bundle.mjs';
import { flightHxCommit, flightHxTree } from '../flight-source-patches.mjs';
import { npmHaxeArgs } from './haxe-args.mjs';
import { haxePublicModules, publishedModules, publicRuntimeModules } from './public-modules.mjs';
import { byteArrayModule, completeExterns, constantNames, constantProbeSource, dictionaryModule, vectorModule } from './haxe-externs.mjs';
import { createRequire } from 'node:module';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const [flightArg, referenceArg, outputArg = path.join(root, 'build/npm/openfl')] = process.argv.slice(2);
if (!flightArg || !referenceArg) throw new Error('Usage: node scripts/npm/build.mjs <Flight-hx checkout> <extracted openfl@9.5.2> [output]');
const flight = flightHxTree(path.resolve(flightArg));
const reference = path.resolve(referenceArg);
const output = path.resolve(outputArg);
const manifest = JSON.parse(readFileSync(path.join(reference, 'package.json'), 'utf8'));
// The Haxe standard library the build compiles with (HAXE_STD_PATH, or the std folder beside the haxe executable)
const haxeStd = process.env.HAXE_STD_PATH ?? path.join(path.dirname(realpathSync(execFileSync('sh', ['-c', `command -v ${process.env.HAXE_COMMAND ?? 'haxe'}`], { encoding: 'utf8' }).trim())), 'std');
// Public OpenFL classes whose OpenFL 9.5.2 API lists members they inherit from their Lime parent, as in stock OpenFL.
// (Font, Window and AssetManifest also extend Lime classes, but the API lists none of their Lime members.)
const limeParents = { 'openfl.display.Application': 'lime.app.Application', 'openfl.utils.AssetLibrary': 'lime.utils.AssetLibrary' };
// The lime runtime holds Lime's classes with state for every other ESM runtime to bind (review-d7e1b0a3), so a page has one
// Lime (one Application.current, window host, gamepad list, font registry). Which classes and members it keeps is read
// from the UMD bundle, which compiles every public class (classMembers).
// JavaScript libraries Lime vendors, by the npm package the reference OpenFL 9.5.2 package depends on for the same code
const limeVendoredLibraries = { 'pako.min.js': 'pako', 'howler.min.js': 'howler' };
if (manifest.name !== 'openfl' || manifest.version !== '9.5.2') throw new Error('Expected the OpenFL 9.5.2 npm reference');
if (run('git', ['rev-parse', 'HEAD'], flight).trim() !== flightHxCommit
    || run('git', ['status', '--porcelain'], flight).trim()) throw new Error('Expected the clean, pinned Flight-hx checkout');

const as3Overrides = new Map([
  ['display/GraphicsPath', [['public var data:openfl.Vector;', 'public var data:*;']]],
  ['display/OpenGLRenderer', [['public var gl:*;', 'public var gl:WebGLRenderingContext;']]],
  ['display/MovieClip', [
    ['public class MovieClip', 'public dynamic class MovieClip'],
    ['addFrameScript(index:int, method:Function)', 'addFrameScript(...arguments)'],
  ]],
  ['external/ExternalInterface', [[
    'call(functionName:String, p1:* = undefined, p2:* = undefined, p3:* = undefined, p4:* = undefined, p5:* = undefined)',
    'call(functionName:String, ...arguments)',
  ]]],
  ['net/SharedObject', [['send(args:Array)', 'send(...arguments)']]],
  ['net/NetConnection', [[
    'connect(command:String, p1:* = undefined, p2:* = undefined, p3:* = undefined, p4:* = undefined, p5:* = undefined)',
    'connect(command:String, ...arguments)',
  ], [
    'public static const CONNECT_SUCCESS:String',
    'public static var defaultObjectEncoding:uint;\n\tpublic var objectEncoding:uint;\n\tpublic function get uri():String { return null; }\n\tpublic function close():void {}\n\tpublic function call(command:String, responder:Responder, ...arguments):void {}\n\tpublic static const CONNECT_SUCCESS:String',
  ]]],
  ['net/NetStream', [[
    'play(url:String, p1:* = undefined, p2:* = undefined, p3:* = undefined, p4:* = undefined, p5:* = undefined)',
    'play(...arguments)',
  ], [
    'public function requestVideoStatus()',
    'public function publish(name:String = null, type:String = "live"):void {}\n\tpublic function send(handlerName:String, ...arguments):void {}\n\tpublic function requestVideoStatus()',
  ]]],
  ['system/Security', ['allowDomain', 'allowInsecureDomain'].map(name => [
    `${name}(p1:* = undefined, p2:* = undefined, p3:* = undefined, p4:* = undefined, p5:* = undefined)`,
    `${name}(...arguments)`,
  ])],
  ['Vector', [
    ['concat(a:openfl.Vector = undefined)', 'concat(...arguments)'],
    ['push(x:*)', 'push(...arguments)'],
    ['splice(pos:int, len:int)', 'splice(pos:int, len:int, ...items)'],
    ['unshift(x:*)', 'unshift(...arguments)'],
  ]],
  ['display3D/VertexBuffer3D', [['uploadFromVector(data:openfl.Vector,', 'uploadFromVector(data:*,']]],
  ['display3D/IndexBuffer3D', [['uploadFromVector(data:openfl.Vector,', 'uploadFromVector(data:*,']]],
  ['display3D/Context3D', [[
    'setProgramConstantsFromVector(programType:String, firstRegister:int, data:openfl.Vector,',
    'setProgramConstantsFromVector(programType:String, firstRegister:int, data:*,',
  ]]],
  ['geom/Matrix3D', [
    ['copyRawDataFrom(vector:openfl.Vector,', 'copyRawDataFrom(vector:*,'],
    ['copyRawDataTo(vector:openfl.Vector,', 'copyRawDataTo(vector:*,'],
  ]],
  ['system/LoaderContext', [['public var checkPolicyFile:Boolean;',
    'public var checkPolicyFile:Boolean;\n\tpublic var imageDecodingPolicy:String;']]],
  ['system/System', [['public static function gc():void {}',
    'public static function gc():void {}\n\tpublic static function pauseForGCIfCollectionImminent(imminence:Number = 0.75):void {}']]],
  ['display3D/textures/VideoTexture', [
    ['import openfl.net.NetStream;', 'import openfl.net.NetStream;\nimport openfl.media.Camera;'],
    ['public function attachNetStream(', 'public function attachCamera(camera:Camera):void {}\n\tpublic function attachNetStream('],
  ]],
  ['display/Stage', [
    ['public function get contentsScaleFactor()', 'public function get browserZoomFactor():Number { return 1; }\n\tpublic function get contentsScaleFactor()'],
    ['public function get color():Object', 'public function get color():*'],
    ['public function set color(value:Object)', 'public function set color(value:*)'],
  ]],
  ['events/Event', [
    ['public static const CANCEL:', 'public static const BROWSER_ZOOM_CHANGE:String = "browserZoomChange";\n\tpublic static const CANCEL:'],
    ['formatToString(className:String, p1:String = undefined, p2:String = undefined, p3:String = undefined, p4:String = undefined, p5:String = undefined)',
      'formatToString(className:String, ...arguments)'],
  ]],
].map(([name, overrides]) => [`lib/openfl/${name}.as`, overrides]));
const declarationOverrides = new Map([
  ['net/NetConnection', ['export class NetConnection extends EventDispatcher {',
    'export class NetConnection extends EventDispatcher {\n\t\tstatic defaultObjectEncoding: number;\n\t\tobjectEncoding: number;\n\t\treadonly uri: string | null;\n\t\tclose(): void;\n\t\tcall(command: string, responder: import("./Responder.js").default, ...args: any[]): void;']],
  ['net/NetStream', ['export class NetStream extends EventDispatcher {',
    'export class NetStream extends EventDispatcher {\n\t\tpublish(name?: string | null, type?: string): void;\n\t\tsend(handlerName: string, ...args: any[]): void;']],
  ['display/Stage', ['get contentsScaleFactor()', 'get browserZoomFactor(): number;\n\t\tget contentsScaleFactor()']],
  ['events/Event', ['static readonly CANCEL', 'static readonly BROWSER_ZOOM_CHANGE = "browserZoomChange";\n\t\tstatic readonly CANCEL']],
  ['system/LoaderContext', ['checkPolicyFile: boolean;',
    'checkPolicyFile: boolean;\n\t\timageDecodingPolicy: "onDemand" | "onLoad";']],
  ['system/System', ['static gc(): void;',
    'static gc(): void;\n\t\tstatic pauseForGCIfCollectionImminent(imminence?: number): void;']],
  ['display3D/textures/VideoTexture', ['attachNetStream(',
    'attachCamera(camera: import("../../media/Camera.js").default | null): void;\n\t\tattachNetStream(']],
].map(([name, override]) => [`lib/openfl/${name}.d.ts`, [override]]));
const shimDeclarations = new Map([
  ['lib/openfl/utils/setInterval.as', `package openfl.utils {
/** @externs */
public function setInterval(closure:Function, delay:Number, ...arguments):uint { return 0; }
}
`],
  ['lib/openfl/utils/clearInterval.as', `package openfl.utils {
/** @externs */
public function clearInterval(id:uint):void {}
}
`],
  ['lib/openfl/events/StatusEvent.as', `package openfl.events {
/** @externs */
public class StatusEvent extends Event {
	public static const STATUS:String = "status";
	public var code:String;
	public var level:String;
	public function StatusEvent(type:String, bubbles:Boolean = false, cancelable:Boolean = false, code:String = "", level:String = "") {
		super(type, bubbles, cancelable);
	}
	override public function clone():Event { return null; }
	override public function toString():String { return null; }
}
}
`],
  ['lib/openfl/events/StatusEvent.d.ts', `import Event from "./Event";

declare namespace openfl.events {
	class StatusEvent extends Event {
		constructor(type: string, bubbles?: boolean, cancelable?: boolean, code?: string, level?: string);
		static readonly STATUS: string;
		code: string;
		level: string;
		clone(): StatusEvent;
		toString(): string;
	}
}
export default openfl.events.StatusEvent;
`],
  ['lib/openfl/net/LocalConnection.as', `package openfl.net {
import openfl.events.EventDispatcher;
/** @externs */
public class LocalConnection extends EventDispatcher {
	public static function get isSupported():Boolean { return false; }
	public function get client():Object { return null; }
	public function set client(value:Object):void {}
	public function get domain():String { return null; }
	public var isPerUser:Boolean;
	public function LocalConnection() {}
	public function allowDomain(...domains):void {}
	public function allowInsecureDomain(...domains):void {}
	public function connect(connectionName:String):void {}
	public function close():void {}
	public function send(connectionName:String, methodName:String, ...arguments):void {}
}
}
`],
  ['lib/openfl/net/LocalConnection.d.ts', `import EventDispatcher from "../events/EventDispatcher";

declare namespace openfl.net {
	class LocalConnection extends EventDispatcher {
		constructor();
		static readonly isSupported: boolean;
		client: any;
		readonly domain: string;
		isPerUser: boolean;
		allowDomain(...domains: string[]): void;
		allowInsecureDomain(...domains: string[]): void;
		connect(connectionName: string): void;
		close(): void;
		send(connectionName: string, methodName: string, ...args: any[]): void;
	}
}
export default openfl.net.LocalConnection;
`],
  ['lib/openfl/media/Camera.as', `package openfl.media {
import openfl.events.EventDispatcher;
/** @externs */
public class Camera extends EventDispatcher {
	public static function get isSupported():Boolean { return false; }
	public static function getCamera(name:String = null):Camera { return null; }
}
}
`],
  ['lib/openfl/media/Camera.d.ts', `import EventDispatcher from "../events/EventDispatcher";

declare namespace openfl.media {
	class Camera extends EventDispatcher {
		private constructor();
		static readonly isSupported: boolean;
		static getCamera(name?: string): Camera | null;
	}
}
export default openfl.media.Camera;
`],
  ['lib/openfl/system/ImageDecodingPolicy.as', `package openfl.system {
/** @externs */
public class ImageDecodingPolicy {
	public static const ON_DEMAND:String = "onDemand";
	public static const ON_LOAD:String = "onLoad";
}
}
`],
  ['lib/openfl/system/ImageDecodingPolicy.d.ts', `declare namespace openfl.system {
	enum ImageDecodingPolicy {
		ON_DEMAND = "onDemand",
		ON_LOAD = "onLoad",
	}
}
export default openfl.system.ImageDecodingPolicy;
`],
]);
// Haxe externs ship as published. The PerspectiveProjection constant is public in the 9.5.2 Haxe API
// but commented out of the published extern; an inline value needs no runtime field.
const haxeOverrides = new Map([
  ['geom/PerspectiveProjection', [[
    '\t// public static inline var TO_RADIAN:Float = 0.01745329251994329577; // Math.PI / 180',
    '\t@:noCompletion public static inline var TO_RADIAN:Float = 0.01745329251994329577; // Math.PI / 180',
  ]]],
].map(([name, overrides]) => [`lib/openfl/${name}.hx`, overrides]));
for (const [filename, overrides] of [...as3Overrides, ...declarationOverrides, ...haxeOverrides]) {
  const source = readFileSync(path.join(reference, filename), 'utf8');
  for (const [expected] of overrides) {
    if (source.split(expected).length !== 2) {
      throw new Error(`Expected exactly one declaration in ${filename}: ${expected}`);
    }
  }
}

const displayEnums = ['BitmapDataChannel', 'BlendMode', 'ShaderParameterType', 'StageAlign', 'StageScaleMode'];
const desktopEnums = ['ClipboardFormats', 'ClipboardTransferMode'];
const globalizationEnums = ['LastOperationStatus'];
const securityEnums = ['CertificateStatus'];
const utilityDeclarations = {
  clearInterval: 'export default function clearInterval(id: number): void;',
  setInterval: 'export default function setInterval(closure: (...args: any[]) => void, delay?: number, ...args: any[]): number;',
};
const compatibilityEnums = new Set([...desktopEnums, ...globalizationEnums, ...securityEnums]);
const display3DEnums = [
  'Context3DBlendFactor', 'Context3DBufferUsage', 'Context3DClearMask', 'Context3DCompareMode',
  'Context3DMipFilter', 'Context3DProfile', 'Context3DProgramFormat', 'Context3DProgramType',
  'Context3DRenderMode', 'Context3DStencilAction', 'Context3DTextureFilter', 'Context3DTextureFormat',
  'Context3DTriangleFace', 'Context3DVertexBufferFormat', 'Context3DWrapMode',
];
const packages = {
  desktop: ['Clipboard', ...desktopEnums],
  display: ['Application', 'Bitmap', 'BitmapData', 'DisplayObject', 'DisplayObjectContainer', 'DisplayObjectRenderer', 'DisplayObjectShader', 'CanvasRenderer', 'DOMRenderer', 'Graphics',
    'InteractiveObject', 'Loader', 'LoaderInfo', 'MovieClip', 'OpenGLRenderer', 'Shader', 'Shape', 'SimpleButton', 'Sprite', 'Stage', 'Stage3D',
    'Tile', 'TileContainer', 'Tilemap', 'Tileset', 'Window', ...displayEnums],
  display3D: ['Context3D', 'IndexBuffer3D', 'Program3D', 'VertexBuffer3D', ...display3DEnums],
  'display3D.textures': ['CubeTexture', 'RectangleTexture', 'Texture', 'TextureBase', 'VideoTexture'],
  filters: ['BevelFilter', 'BitmapFilter', 'BitmapFilterType', 'BlurFilter', 'ColorMatrixFilter', 'ConvolutionFilter', 'DisplacementMapFilter', 'DisplacementMapFilterMode', 'DropShadowFilter', 'GlowFilter', 'ShaderFilter'],
  globalization: globalizationEnums,
  geom: ['ColorTransform', 'Matrix', 'Matrix3D', 'Point', 'Rectangle', 'Transform', 'Utils3D', 'Vector3D'],
  events: ['AsyncErrorEvent', 'NetStatusEvent', 'ErrorEvent', 'Event', 'EventDispatcher', 'EventPhase', 'FocusEvent', 'GameInputEvent', 'IOErrorEvent', 'KeyboardEvent', 'MouseEvent', 'ProgressEvent', 'RenderEvent', 'TextEvent', 'TimerEvent', 'UncaughtErrorEvent', 'UncaughtErrorEvents'],
  media: ['ID3Info', 'Sound', 'SoundChannel', 'SoundLoaderContext', 'SoundMixer', 'SoundTransform', 'Video'],
  net: ['NetConnection', 'NetStream', 'ObjectEncoding', 'URLRequest', 'URLRequestHeader'],
  security: securityEnums,
  text: ['Font', 'FontStyle', 'FontType', 'TextField', 'TextFormat', 'TextFormatAlign'],
  ui: ['GameInput', 'GameInputControl', 'GameInputDevice', 'Multitouch', 'MultitouchInputMode', 'Keyboard', 'Mouse', 'MouseCursor'],
  utils: ['AGALMiniAssembler', 'AssetLibrary', 'AssetManifest', 'Assets', 'ByteArray', 'CompressionAlgorithm', 'Endian', 'Timer', 'getTimer'],
};
// Matrix3D and the AMF codec both construct OpenFL Vectors. Keep those APIs
// in one compilation so ESM callers see the same Vector constructor.
const geometry2D = new Set(['Matrix', 'Point', 'Rectangle']);
const geometry2DTypes = [...geometry2D].map(name => `openfl.geom.${name}`);
// 3D geometry has its own runtime, which shares core's Vector, so a consumer of core alone (ByteArray) does
// not carry it.
const geometry3D = new Set(['Matrix3D', 'Utils3D', 'Vector3D']);
const geometry3DTypes = [...geometry3D].map(name => `openfl.geom.${name}`);
const enumExports = new Set([
  ...displayEnums, ...display3DEnums, ...desktopEnums, ...globalizationEnums, ...securityEnums, 'TextFormatAlign', 'EventPhase', 'ObjectEncoding',
  'FontStyle', 'FontType', 'MultitouchInputMode', 'CompressionAlgorithm', 'Endian', 'MouseCursor', 'BitmapFilterType', 'DisplacementMapFilterMode',
]);
const types = Object.entries(packages).flatMap(([group, names]) => names.filter(name => !enumExports.has(name) && name !== 'getTimer').map(name => `openfl.${group}.${name}`));

const displayEvents = new Set(['FocusEvent', 'KeyboardEvent', 'MouseEvent', 'RenderEvent', 'UncaughtErrorEvent', 'UncaughtErrorEvents']);
const displayInput = new Set(['Mouse', 'MouseCursor']);
const displayText = new Set(['TextField', 'TextFormat', 'TextFormatAlign']);
const displayMedia = new Set(['Video', 'NetConnection', 'NetStream']);
const displayUtilities = new Set(['AGALMiniAssembler', 'Assets', 'AssetLibrary', 'getTimer']);
// Display objects construct these, so their public module must be the display runtime's own class.
const displayGeometry = new Set(['ColorTransform', 'Transform']);
const displayTypes = types.filter(type => {
  const name = type.split('.').at(-1);
  return type.startsWith('openfl.display.') || type.startsWith('openfl.display3D.') || type.startsWith('openfl.filters.') ||
    name === 'Clipboard' || displayGeometry.has(name) || displayEvents.has(name) || displayText.has(name) ||
    displayUtilities.has(name) || displayMedia.has(name) || displayInput.has(name);
});
const mediaTypes = types.filter(type => type.startsWith('openfl.media.') && !displayMedia.has(type.split('.').at(-1)));
const inputTypes = types.filter(type => (type.startsWith('openfl.ui.') && !displayInput.has(type.split('.').at(-1))) || type === 'openfl.events.GameInputEvent');
const temporary = mkdtempSync(path.join(os.tmpdir(), 'openfl-npm-'));
try {
  const entry = path.join(temporary, 'entry.mjs');
  const runtime = path.join(temporary, 'flight-bundled.mjs');
  const bundleFlightJs = await createOpenflFlightBundler(flight);
  // The @flighthq specifiers the ESM runtimes import; each Flight source file they reach becomes one module,
  // lib-esm/_gen/flight/<package>/<file>.js (flightModulePath)
  const flightUsed = new Set();
  const { build } = await import(pathToFileURL(path.join(flight, 'node_modules/esbuild/lib/main.js')));
  const reports = {};
  const referenceModules = path.join(reference, 'lib/openfl');
  const { default: ts } = await import(pathToFileURL(path.join(flight, 'node_modules/typescript/lib/typescript.js')));
  const packaged = new Set(['Lib', 'Vector', ...Object.entries(packages).flatMap(([group, names]) =>
    names.map(name => group.replaceAll('.', '/') + '/' + name))]);
  const extraModules = publicRuntimeModules(ts, reference, path.join(root, 'openfl/src/openfl'), packaged);
  const extraPaths = new Set(extraModules.map(module => module.subpath));
  writeFileSync(path.join(temporary, 'NpmPublicModules.hx'), haxePublicModules(extraModules));
  const classes = extraModules.filter(module => module.expression?.startsWith('NpmProperties.runtimeValue'))
    .map(module => ['openfl', module.group, module.name].filter(Boolean).join('.'));

  // Each public class has one owning runtime. Its lib-esm module exports that runtime's class, and every
  // runtime that may import the owner binds to it instead of compiling a copy, so `instanceof` and `is`
  // agree whichever module made an instance (the pattern ColorTransform and Transform started).
  const runtimeDependencies = {
    // Media, input, font and display reach Lime's state (lime.app.Application through Future and System, as in stock
    // Lime; the gamepad hosts; the font registry), and each binds the lime runtime's, so a page has one Lime
    // (review-d7e1b0a3). The lime runtime names no OpenFL class.
    // Core's Haxe classes (the standard library, OpenFL's and Lime's internals) are bound by every runtime after it,
    // lime included, so a page compiles each once (review-78c6f101).
    core: [], lime: ['core'], 'geometry-2d': [], 'geometry-3d': ['core'], font: ['core', 'lime'], input: ['core', 'lime'],
    media: ['core', 'lime'], display: ['core', 'geometry-2d', 'geometry-3d', 'lime', 'font', 'input', 'media'],
    public_extras: ['core', 'geometry-2d', 'geometry-3d', 'lime', 'font', 'input', 'media', 'display'],
  };
  // Public modules a runtime earlier than their usual one already compiles, because it constructs them;
  // the later runtimes import them from it.
  const runtimeOwnerOverrides = new Map(Object.entries({
    core: ['errors/EOFError', 'errors/Error', 'errors/IOError', 'errors/RangeError', 'errors/TypeError', 'events/HTTPStatusEvent',
      'events/IEventDispatcher', 'events/SecurityErrorEvent', 'net/URLLoader', 'net/URLRequestDefaults', 'utils/Future',
      'utils/IDataInput', 'utils/IDataOutput', 'utils/IExternalizable'],
    media: ['events/SampleDataEvent'],
    font: ['text/TextFormat'],
    display: ['display/FrameLabel', 'display/GraphicsBitmapFill', 'display/GraphicsEndFill', 'display/GraphicsGradientFill',
      'display/GraphicsPath', 'display/GraphicsQuadPath', 'display/GraphicsShaderFill', 'display/GraphicsSolidFill',
      'display/GraphicsStroke', 'display/GraphicsTrianglePath', 'display/IBitmapDrawable', 'display/IGraphicsData',
      'display/IGraphicsFill', 'display/IGraphicsPath', 'display/IGraphicsStroke', 'display/ITileContainer',
      'display/JPEGEncoderOptions', 'display/PNGEncoderOptions', 'display/ShaderInput', 'display/ShaderParameter',
      'errors/ArgumentError', 'errors/IllegalOperationError', 'events/ActivityEvent',
      'events/FullScreenEvent', 'events/TouchEvent', 'filters/BitmapFilterShader', 'media/Camera', 'net/Responder',
      'system/ApplicationDomain', 'system/LoaderContext', 'system/SecurityDomain', 'text/TextLineMetrics',
      'utils/AssetCache', 'utils/IAssetCache', 'utils/Namespace', 'utils/QName'],
  }).flatMap(([module, paths]) => paths.map(subpath => [subpath, module])));
  function runtimeOwner(group, name) {
    const subpath = [group.replaceAll('.', '/'), name].filter(Boolean).join('/');
    return runtimeOwnerOverrides.get(subpath) ?? (subpath === 'utils/Dictionary' ? 'dictionary'
      : extraPaths.has(subpath) ? 'public_extras'
      : compatibilityEnums.has(name) ? 'compat-enums'
      : group === 'geom' && geometry2D.has(name) ? 'geometry-2d'
      : group === 'geom' && geometry3D.has(name) ? 'geometry-3d'
      : group === 'display' || group.startsWith('display3D') || group === 'filters' || name === 'Clipboard' || displayGeometry.has(name) || displayUtilities.has(name) || displayMedia.has(name) || displayInput.has(name) || displayEvents.has(name) || displayText.has(name) ? 'display'
      : group === 'text' ? 'font' : group === 'media' ? 'media' : group === 'ui' || name === 'GameInputEvent' ? 'input' : 'core');
  }
  // The public classes (not enums or functions) with the runtime that owns each and the Haxe type behind it.
  const publicClasses = [
    { group: '', name: 'Vector', type: 'openfl.VectorData', owner: 'core' },
    { group: '', name: 'Lib', type: 'openfl.Lib', owner: 'display' },
    ...types.map(type => {
      const parts = type.split('.');
      const name = parts.pop();
      const group = parts.slice(1).join('.');
      return { group, name, type: name === 'ByteArray' ? 'openfl.utils.ByteArrayData' : type, owner: runtimeOwner(group, name) };
    }),
    ...extraModules.filter(module => module.expression?.startsWith('NpmProperties.runtimeValue')).map(({ group, name, expression }) =>
      ({ group, name, type: ['openfl', group, name].filter(Boolean).join('.'), owner: runtimeOwner(group, name), expression })),
  ];
  const ownedClasses = module => publicClasses.filter(entry => entry.owner === module);
  // The owner exports each class it owns that its fixed api in OpenFLNpm.hx does not already list.
  function writeOwnedExports(module) {
    const assignments = (module ? ownedClasses(module).filter(entry => runtimeOwnerOverrides.has([entry.group.replaceAll('.', '/'), entry.name].filter(Boolean).join('/'))) : [])
      .map(({ group, name, type }) => `set(api, ${JSON.stringify(group)}, ${JSON.stringify(name)}, NpmProperties.runtimeValue(${JSON.stringify(type)}));`);
    writeFileSync(path.join(temporary, 'NpmOwned.hx'), `class NpmOwned {
  public static function add(api:Dynamic):Dynamic {
    ${assignments.join('\n    ')}
    return api;
  }

  private static function set(api:Dynamic, path:String, name:String, value:Dynamic):Void {
    var group = api;
    if (path != "") for (part in path.split(".")) {
      if (!Reflect.hasField(group, part)) Reflect.setField(group, part, {});
      group = Reflect.field(group, part);
    }
    Reflect.setField(group, name, value);
  }
}
`);
  }

  async function compile(name, keptTypes, define = null, externs = {}, classPaths = [], macros = []) {
    const module = name.replace(/^esm-/u, '');
    const owner = Object.hasOwn(runtimeDependencies, module) ? module : null;
    writeOwnedExports(owner);
    // A runtime keeps every public class it owns whole, as its public module exposes all of its members.
    if (owner) keptTypes = [...new Set([...keptTypes, ...ownedClasses(owner).map(({ type }) => type)])];
    // A public class that extends a Lime class keeps its Lime parent whole, as stock's bundle carries the inherited
    // members (AssetLibrary.getText, Application.createWindow) that the OpenFL API lists. A parent bound from the lime
    // runtime is kept there.
    keptTypes = [...new Set([...keptTypes, ...keptTypes.flatMap(type => limeParents[type] ? [limeParents[type]] : [])])]
      .filter(type => !Object.hasOwn(externs, type));
    const timerMethods = define === 'npm_esm_display' ? ['setTimeout', 'clearTimeout', 'setInterval', 'clearInterval'] : [];
    run(process.env.HAXE_COMMAND ?? 'haxe', [
      ...npmHaxeArgs(flight, [path.join(root, 'scripts/npm'), temporary, ...classPaths]),
      ...keptTypes.flatMap(type => ['--macro', `keep("${type}")`]), ...macros.flatMap(call => ['--macro', call]),
      ...timerMethods.flatMap(method => ['--macro', `haxe.macro.Compiler.addMetadata("@:keep", "openfl.Lib", "${method}", true)`]),
      // The npm runtime exposes native JavaScript property descriptors.
      '-D', 'openfl_big_endian', '-D', 'no-inline', '-dce', 'full', '--macro', 'EsmGenerator.use()',
      ...Object.entries(externs).flatMap(([type, binding]) => [
        '--macro', `haxe.macro.Compiler.exclude("${type}", false)`,
        '--macro', `haxe.macro.Compiler.addMetadata('@:native("${binding}")', "${type}")`,
      ]),
      ...(define ? ['-D', define] : []), '-main', 'OpenFLNpm', '-js', entry,
    ], temporary);
    writeFileSync(entry, withHaxeRuntime(readFileSync(entry, 'utf8')) + '\nexport default $OpenFLNpm.api;\n');
    // The UMD bundle holds everything; each ESM runtime imports Flight's packages from lib-esm/_gen/flight
    reports[name] = await bundleFlightJs({
      entry, outfile: runtime, platform: 'browser',
      flightModules: name === 'umd' ? null : { path: specifier => `./flight/${bundleFlightJs.flightModulePath(specifier)}`, used: flightUsed },
    });
    // openfl depends on lime, as stock OpenFL does (2026-12-26), so Lime's Haxe classes compile into these runtimes as
    // they do into stock's lib/_gen/lime and dist/openfl.js. The JavaScript files Lime vendors must be libraries the
    // reference package also ships, as its own npm dependencies; anything else from Lime is a leak.
    const limeInputs = Object.keys(reports[name].inputs).filter(filename => /(?:^|[/\\])(?:lime|host-lime)(?:[/\\]|$)/iu.test(filename));
    const unshipped = limeInputs.filter(filename => {
      const dependency = limeVendoredLibraries[path.basename(filename)];
      return dependency === undefined || !Object.hasOwn(manifest.dependencies ?? {}, dependency);
    });
    if (unshipped.length) throw new Error(`Lime inputs in ${name} that the OpenFL 9.5.2 package does not ship: ${unshipped.join(', ')}`);
  }

  const royaleEmbedRuntime = readFileSync(new URL('./royale/embed-runtime.js', import.meta.url), 'utf8');
  const dictionaryRuntime = readFileSync(new URL('./royale/dictionary-runtime.js', import.meta.url), 'utf8');
  // Lib is a root module, outside the package groups; the UMD namespace exposes all of its statics.
  await compile('umd', [...new Set([...types, ...classes, 'openfl.Lib', 'openfl.utils.Future'])], 'npm_public_extras');
  const umdSource = readFileSync(runtime, 'utf8');
  const limeUse = classMembers(umdSource, type => type.startsWith('lime.') && limeTypeBindable(type));
  for (const minify of [false, true]) {
    const filename = `dist/openfl${minify ? '.min' : ''}.js`;
    const { outputFiles } = await build({
      entryPoints: [runtime], outfile: path.join(output, filename), bundle: true, write: false,
      format: 'iife', globalName: 'openflExports', minify, logLevel: 'silent', sourcemap: 'linked',
      legalComments: minify ? 'linked' : 'inline',
      banner: { js: `(function(root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory();
  else if (typeof define === 'function' && define.amd) define([], factory);
  else root.openfl = factory();
})(globalThis, function() {` },
      footer: { js: `  ${royaleEmbedRuntime}
  ${dictionaryRuntime}
  const { Vector, Lib, ...groups } = openflExports.default;
  const { Dictionary, operations } = createDictionaryRuntime();
  groups.utils.Dictionary = Dictionary;
  const api = Object.assign({ Vector, Lib }, groups, ...Object.values(groups));
  Object.defineProperty(api, '__royaleDictionaryOps', { value: operations });
  return installRoyaleEmbedRuntime(api);
});` },
    });
    for (const file of outputFiles) put(path.relative(output, file.path), file.contents);
    const bytes = outputFiles.find(file => file.path.endsWith(path.basename(filename))).contents;
    const gzip = gzipSync(bytes);
    reports[filename] = { bytes: bytes.length, gzip: gzip.length };
    if (minify) {
      put(filename + '.gz', gzip);
      put(filename + '.br', brotliCompressSync(bytes));
    }
  }

  await compile('esm-compat-enums', [], 'npm_esm_compat_enums');
  put('lib-esm/_gen/compat-enums.js', readFileSync(runtime));
  // Matrix uses Vector3D only as a parameter type, so the 2D runtime leaves it out rather than compile a
  // second copy (or import 3D geometry and core). The generated code must not name it.
  await compile('geometry-2d', geometry2DTypes, 'npm_geometry_2d', { 'openfl.geom.Vector3D': 'openflGeometry2DTypeOnlyVector3D' });
  if (readFileSync(runtime, 'utf8').includes('openflGeometry2DTypeOnlyVector3D')) {
    throw new Error('The 2D geometry runtime uses Vector3D at run time; import it from geometry-3d');
  }
  put('lib-esm/_gen/geometry-2d.js', readFileSync(runtime));
  const coreKept = [...types.filter(type => !geometry2DTypes.includes(type) && !geometry3DTypes.includes(type) && type !== 'openfl.text.Font' && !inputTypes.includes(type) && !mediaTypes.includes(type) && !displayTypes.includes(type)), 'openfl.utils.Future'];
  // Core's Haxe classes that a type path names (each in its own module: the standard library, OpenFL's and Lime's
  // internals) are the page's one copy. Core keeps each whole as far as the UMD bundle, which compiles every public
  // class, uses it, so a later runtime that binds one finds every member it uses; a kept member can bring in another
  // class, so this repeats until core's set is stable.
  const publicTypes = new Set(publicClasses.map(({ type }) => type));
  const coreSharedIn = source => [...source.matchAll(/^var \$(\w+) = \$hx(?:Classes|Enums)\["([\w.]+)"\]/gmu)].map(([, , type]) => type)
    // HxOverrides and js.Boot are the compiler's helpers for each output: generated code names them directly ($js_Boot)
    // rather than through a binding. Type returns ValueType, which Type.hx declares beside it, so no type path binds it:
    // each runtime keeps both, or a later runtime would compare core's ValueType.TObject with its own and never match
    .filter(type => !publicTypes.has(type) && !/^(?:OpenFLNpm|Npm\w*|HxOverrides|js\.Boot|Type)$/u.test(type) && sharedTypeBindable(type));
  let coreShared = [];
  writeFileSync(path.join(temporary, 'NpmCore.hx'), 'class NpmCore {\n  public static function table():Dynamic return {};\n}\n');
  await compile('esm-core', coreKept, 'npm_esm_core');
  for (let pass = 0; ; pass++) {
    const found = coreSharedIn(readFileSync(runtime, 'utf8'));
    if (pass > 0 && found.every(type => coreShared.includes(type))) break;
    if (pass > 4) throw new Error('Core\'s shared classes did not settle');
    coreShared = [...new Set([...coreShared, ...found])].sort();
    const use = classMembers(umdSource, type => coreShared.includes(type));
    writeFileSync(path.join(temporary, 'NpmCore.hx'), `class NpmCore {
  public static function table():Dynamic {
    final roots:Array<Dynamic> = [${coreShared.join(', ')}];
    final classes:haxe.DynamicAccess<Dynamic> = js.Syntax.code("typeof $hxClasses === \\"undefined\\" ? {} : $hxClasses");
    final table:haxe.DynamicAccess<Dynamic> = {};
    for (name in classes.keys()) table[name] = classes[name];
    final enums:haxe.DynamicAccess<Dynamic> = js.Syntax.code("typeof $hxEnums === \\"undefined\\" ? {} : $hxEnums");
    for (name in enums.keys()) table[name] = enums[name];
    // One class and enum table and one set of type markers for the page, so the shared Std, Type and js.Boot see
    // every runtime's classes and recognise every runtime's Int, Dynamic, Class and Enum (useCoreTables)
    table["$hx"] = js.Syntax.code("{ classes: $hxClasses, enums: $hxEnums, Int: $Int, Dynamic: $Dynamic, Class: $Class, Enum: $Enum }");
    js.Syntax.code("void {0}", roots);
    return table;
  }
}
`);
    writeFileSync(path.join(temporary, 'NpmCoreKeep.hx'), `class NpmCoreKeep {
  public static function use():Void {
    ${[...use].flatMap(([type, { instance, statics }]) => [
      ...[...instance].map(field => `haxe.macro.Compiler.addMetadata("@:keep", "${type}", "${field}", false);`),
      ...[...statics].map(field => `haxe.macro.Compiler.addMetadata("@:keep", "${type}", "${field}", true);`),
    ]).join('\n    ')}
  }
}
`);
    await compile('esm-core', coreKept, 'npm_esm_core', {}, [], ['NpmCoreKeep.use()']);
  }
  const coreSource = readFileSync(runtime, 'utf8');
  coreShared = coreSharedIn(coreSource).sort();
  put('lib-esm/_gen/core.js', coreSource);
  // How a runtime after core binds core's shared classes
  const coreBinding = type => `openflCore_${type.replaceAll('.', '_')}`;
  // A runtime after core registers its classes and enums in core's tables and uses core's type markers: the shared
  // Type.resolveClass reads one table, and the shared js.Boot compares a type against core's Int, Dynamic, Class and Enum
  const coreTables = { hxClasses: 'classes', hxEnums: 'enums', Int: 'Int', Dynamic: 'Dynamic', Class: 'Class', Enum: 'Enum' };
  function useCoreTables(module, source, variable) {
    let replaced = 0;
    const result = source.replace(/^var \$(hxClasses|hxEnums|Int|Dynamic|Class|Enum) = \{\};$/gmu, (_, name) => {
      replaced++;
      return `var $${name} = ${variable}.__core["$hx"].${coreTables[name]};`;
    });
    if (!/^var \$hxClasses = /mu.test(source)) throw new Error(`The ${module} runtime declares no class table`);
    if (/^var \$(hxClasses|hxEnums|Int|Dynamic|Class|Enum) = (?!\{\};)/mu.test(source) || !replaced) throw new Error(`The ${module} runtime declares its tables in an unexpected form`);
    return result;
  }
  // lime.ui.Window names OpenFL's Stage (`#if openfl`, as stock's) as its stage field's type. The lime runtime compiles
  // with an empty extern Stage first on its class path, so OpenFL's display package (and openfl.Lib, whose __init__
  // would keep all of it) is not loaded, and the generated code must not name it.
  const limeOnly = path.join(temporary, 'lime-only');
  mkdirSync(path.join(limeOnly, 'openfl/display'), { recursive: true });
  writeFileSync(path.join(limeOnly, 'openfl/display/Stage.hx'), `package openfl.display;

/** The lime runtime's Stage: lime.ui.Window's field type only (scripts/npm/build.mjs) **/
@:native("openflLimeTypeOnlyStage") extern class Stage {}
`);
  // Its roots are the UMD bundle's Lime classes with state, each with the members the bundle keeps, which are all any
  // runtime uses
  writeFileSync(path.join(temporary, 'NpmLime.hx'), `class NpmLime {
  public static function roots():Array<Dynamic> return [${[...limeUse.keys()].join(', ')}];
}
`);
  writeFileSync(path.join(temporary, 'NpmLimeKeep.hx'), `class NpmLimeKeep {
  public static function use():Void {
    ${[...limeUse].flatMap(([type, { instance, statics }]) => [
      ...[...instance].map(field => `haxe.macro.Compiler.addMetadata("@:keep", "${type}", "${field}", false);`),
      ...[...statics].map(field => `haxe.macro.Compiler.addMetadata("@:keep", "${type}", "${field}", true);`),
    ]).join('\n    ')}
  }
}
`);
  const limeCore = coreShared.filter(type => !type.startsWith('openfl.'));
  await compile('esm-lime', [], 'npm_esm_lime', Object.fromEntries(limeCore.map(type => [type, coreBinding(type)])), [limeOnly], ['NpmLimeKeep.use()']);
  const limeSource = readFileSync(runtime, 'utf8');
  const limePrefix = ['import openflRuntime0 from "./core.js";',
    ...limeCore.map(type => `const ${coreBinding(type)} = openflRuntime0.__core[${JSON.stringify(type)}];`)];
  if (limeSource.includes('openflLimeTypeOnlyStage')) throw new Error('The lime runtime uses OpenFL\'s Stage at run time');
  const openflInLime = [...new Set([...limeSource.matchAll(/\$hxClasses\["(openfl\.[\w.]+)"\]/gu)].map(([, type]) => type))];
  if (openflInLime.length) throw new Error(`OpenFL classes in the lime runtime: ${openflInLime.join(', ')}`);
  // Its Lime classes with state, which the other runtimes bind rather than compile
  const limeShared = [...new Set([...limeSource.matchAll(/\$hxClasses\["(lime\.[\w.]+)"\]/gu)].map(([, type]) => type))]
    .filter(limeTypeBindable);
  for (const type of limeUse.keys()) {
    if (!limeShared.includes(type) && !coreShared.includes(type)) throw new Error(`Neither the lime runtime nor core registers ${type}`);
  }
  put('lib-esm/_gen/lime.js', [...limePrefix, useCoreTables('lime', limeSource, 'openflRuntime0')].join('\n'));
  // Font's ByteArray is core's (openfl.text.Font binds it by this name).
  await compileWithSharedRuntime('font', ['openfl.text.Font', 'openfl.text.TextFormat'],
    ['const $openflFontByteArray = openflRuntime0.utils.ByteArray;']);
  async function compileWithSharedRuntime(module, keptTypes, prefix = []) {
    const imports = [];
    const bindings = [];
    const externs = {};
    for (const dependency of runtimeDependencies[module]) {
      const variable = `openflRuntime${imports.length}`;
      imports.push(`import ${variable} from "./${dependency}.js";`);
      for (const { group, name, type } of ownedClasses(dependency)) {
        const binding = `openflShared_${[...group.split('.'), name].filter(Boolean).join('_')}`;
        externs[type] = binding;
        bindings.push(`const ${binding} = ${variable}.${[group, name].filter(Boolean).join('.')};`);
      }
      for (const type of dependency === 'core' ? coreShared : []) {
        externs[type] = coreBinding(type);
        bindings.push(`const ${coreBinding(type)} = ${variable}.__core[${JSON.stringify(type)}];`);
      }
      for (const type of dependency === 'lime' ? limeShared : []) {
        const binding = `openflShared_${type.replaceAll('.', '_')}`;
        externs[type] = binding;
        bindings.push(`const ${binding} = ${variable}.__lime[${JSON.stringify(type)}];`);
      }
    }
    const kept = keptTypes.filter(type => !Object.hasOwn(externs, type));
    // A runtime that binds Lime's Window but does not depend on display compiles with the lime runtime's type-only Stage,
    // as typing Window would otherwise load OpenFL's display package
    const typeOnlyStage = runtimeDependencies[module].includes('lime') && !runtimeDependencies[module].includes('display') && module !== 'display';
    await compile(`esm-${module}`, kept, `npm_esm_${module.replaceAll('-', '_')}`, externs, typeOnlyStage ? [limeOnly] : []);
    const source = readFileSync(runtime, 'utf8');
    if (typeOnlyStage && source.includes('openflLimeTypeOnlyStage')) throw new Error(`The ${module} runtime uses OpenFL's Stage at run time`);
    const coreIndex = runtimeDependencies[module].indexOf('core');
    put(`lib-esm/_gen/${module}.js`, [...imports, ...prefix, ...bindings, coreIndex < 0 ? source : useCoreTables(module, source, `openflRuntime${coreIndex}`)].join('\n'));
  }
  await compileWithSharedRuntime('geometry-3d', geometry3DTypes);
  await compileWithSharedRuntime('input', inputTypes);
  await compileWithSharedRuntime('media', mediaTypes);
  await compileWithSharedRuntime('display', displayTypes);
  // public_extras exposes only the extras it owns; the others are bound to their owning runtime.
  writeFileSync(path.join(temporary, 'NpmPublicModules.hx'), haxePublicModules(extraModules.filter(module =>
    !module.expression?.startsWith('NpmProperties.runtimeValue') || runtimeOwner(module.group, module.name) === 'public_extras')));
  await compileWithSharedRuntime('public_extras', classes);
  // One copy of each Flight package for the page (review-f131e81e). Bundled into each runtime, a package's module state
  // (host-web's window registry, the input ingress, the audio context) was per runtime, and stayed consistent only
  // because of which runtime made each call. Each Flight source file the runtimes reach is now one module, with its
  // imports pointing at the others, so every runtime shares it; and as Flight declares its packages side-effect free,
  // a consumer's bundler still leaves out the files nothing uses (agents/flight-gaps.md).
  for (const [file, contents] of await bundleFlightJs.writeFlightModules([...flightUsed])) put(`lib-esm/_gen/flight/${file}`, contents);
  // Flight source reaches a page only through those modules: no runtime bundles any
  for (const [name, report] of Object.entries(reports)) {
    if (name === 'umd' || !report?.outputs) continue;
    const emitted = Object.values(report.outputs).flatMap(out => Object.entries(out.inputs).filter(([, { bytesInOutput }]) => bytesInOutput > 0).map(([input]) => input));
    const flightSource = emitted.find(input => /[/\\]flight[/\\]packages[/\\]/u.test(input));
    if (flightSource) throw new Error(`The ${name} runtime bundles Flight source ${flightSource}; it must import its module`);
  }

  // One page has one Lime (review-d7e1b0a3). A Lime class compiled into another runtime would be a second copy: with
  // state, a second Lime (two Application.current values, window hosts and gamepad lists); without, a copy whose
  // instances lack the members the lime runtime's code calls on them (each runtime keeps only what it uses). Every Lime
  // class a runtime that binds the lime runtime uses is the lime runtime's, except a module's secondary types, which a
  // type path cannot name. Core is below lime (the Point and ByteArray consumers load no Lime) and keeps its own
  // stateless helpers (compression buffers, the asset manifest codec), whose instances stay in core.
  const outsideLime = [];
  for (const module of Object.keys(runtimeDependencies).filter(module => runtimeDependencies[module].includes('lime'))) {
    for (const [, type] of readFileSync(path.join(output, `lib-esm/_gen/${module}.js`), 'utf8').matchAll(/\$hxClasses\["(lime\.[\w.]+)"\]/gu)) {
      if (limeTypeBindable(type)) outsideLime.push(`${type} in ${module}`);
    }
  }
  if (outsideLime.length) {
    throw new Error(`Lime classes compiled outside the lime runtime:\n  ${[...new Set(outsideLime)].join('\n  ')}`);
  }
  // A runtime that binds a Lime class names its statics and, through super calls, its prototype: each must be a member
  // the lime runtime kept
  // and likewise each of core's shared classes a later runtime binds
  const sharedOwners = [
    { name: 'the lime runtime', source: limeSource, bindings: new Map(limeShared.map(type => [`openflShared_${type.replaceAll('.', '_')}`, type])), pattern: /\b(openflShared_lime\w*)\.(prototype\.)?([A-Za-z_]\w*)/gu },
    { name: 'core', source: coreSource, bindings: new Map(coreShared.map(type => [coreBinding(type), type])), pattern: /\b(openflCore_\w+)\.(prototype\.)?([A-Za-z_]\w*)/gu },
  ];
  const missingShared = [];
  for (const { name, source: ownerSource, bindings, pattern } of sharedOwners) {
    const variables = new Map([...ownerSource.matchAll(/^var \$(\w+) = \$hxClasses\["([\w.]+)"\]/gmu)].map(([, variable, type]) => [type, variable]));
    const enumTypes = new Set([...ownerSource.matchAll(/^var \$\w+ = \$hxEnums\["([\w.]+)"\]/gmu)].map(([, type]) => type));
    const kept = new Set([...ownerSource.matchAll(/^\$(\w+)(\.prototype)?(?:\.(\w+)|\["(\w+)"\]) = /gmu)]
      .map(([, variable, prototype = '', dotted, quoted]) => `${variable}${prototype}.${dotted ?? quoted}`));
    for (const module of Object.keys(runtimeDependencies)) {
      if (!existsSync(path.join(output, `lib-esm/_gen/${module}.js`))) continue;
      const source = readFileSync(path.join(output, `lib-esm/_gen/${module}.js`), 'utf8');
      for (const [, binding, prototype = '', field] of source.matchAll(pattern)) {
        const type = bindings.get(binding);
        // A constructor's super call is the class's own call
        if (!type || enumTypes.has(type) || field === 'prototype' || (!prototype && (field === 'call' || field === 'apply')) || /^__(?:name|super|interfaces|properties)__$/u.test(field)) continue;
        if (!kept.has(`${variables.get(type)}.${prototype}${field}`)) missingShared.push(`${type}${prototype ? '#' : '.'}${field} in ${module} (${name} left it out)`);
      }
    }
  }
  if (missingShared.length) throw new Error(`Members of bound classes their owner left out:\n  ${[...new Set(missingShared)].join('\n  ')}`);
  const outsideCore = [];
  for (const module of Object.keys(runtimeDependencies).filter(module => runtimeDependencies[module].includes('core'))) {
    for (const [, type] of readFileSync(path.join(output, `lib-esm/_gen/${module}.js`), 'utf8').matchAll(/^var \$\w+ = \$hx(?:Classes|Enums)\["([\w.]+)"\]/gmu)) {
      if (coreShared.includes(type)) outsideCore.push(`${type} in ${module}`);
    }
  }
  if (outsideCore.length) throw new Error(`Core's shared classes compiled again outside core:\n  ${[...new Set(outsideCore)].join('\n  ')}`);
  // An enum declared beside another type (ValueType in Type.hx) cannot be bound, so a later runtime may hold its own
  // copy; a value core returns is then core's, and comparing it with the runtime's own constant never matches
  const coreEnums = new Set([...coreSource.matchAll(/^var \$\w+ = \$hxEnums\["([\w.]+)"\]/gmu)].map(([, type]) => type));
  const crossedEnums = [];
  for (const module of Object.keys(runtimeDependencies).filter(module => runtimeDependencies[module].includes('core'))) {
    const source = readFileSync(path.join(output, `lib-esm/_gen/${module}.js`), 'utf8');
    for (const [, variable, type] of source.matchAll(/^var \$(\w+) = \$hxEnums\["([\w.]+)"\]/gmu)) {
      if (!coreEnums.has(type)) continue;
      if (crossedEnumPattern(variable).test(source)) crossedEnums.push(`${type} in ${module}`);
    }
  }
  if (crossedEnums.length) throw new Error(`A value from core compared with a runtime's own copy of core's enum:\n  ${crossedEnums.join('\n  ')}`);
  // Every generated $-prefixed name a runtime uses must be declared or imported in it: a reference to a class the
  // runtime does not compile (public_extras once named display's FlightWebFrame) throws only when that code runs
  const undeclaredNames = [];
  const generatedFiles = [
    ...readdirSync(path.join(output, 'lib-esm/_gen')).filter(file => file.endsWith('.js')).sort()
      .map(file => [`lib-esm/_gen/${file}`, readFileSync(path.join(output, 'lib-esm/_gen', file), 'utf8')]),
    ['the UMD bundle\'s Haxe output', umdSource],
  ];
  for (const [file, source] of generatedFiles) {
    for (const [name, line] of undeclaredIdentifiers(source)) undeclaredNames.push(`${name} in ${file}:${line}`);
  }
  if (undeclaredNames.length) throw new Error(`Generated names used but not declared or imported:\n  ${undeclaredNames.join('\n  ')}`);
  // A public class compiled into a runtime other than its owner is a second class with the same name:
  // instances from one fail `instanceof` against the other. Fail the build instead.
  const duplicates = [];
  for (const module of Object.keys(runtimeDependencies)) {
    const registered = new Set([...readFileSync(path.join(output, `lib-esm/_gen/${module}.js`), 'utf8')
      .matchAll(/\$hxClasses\["([\w.]+)"\]/gu)].map(([, type]) => type));
    for (const { type, owner } of publicClasses) {
      if (owner !== module && registered.has(type)) duplicates.push(`${type} in ${module} (owner ${owner})`);
    }
  }
  if (duplicates.length) throw new Error(`Public classes compiled outside their owning runtime:\n  ${duplicates.join('\n  ')}`);
  put('lib-esm/_gen/dictionary.js', dictionaryRuntime + '\nexport default { utils: { Dictionary: createDictionaryRuntime().Dictionary } };\n');
  for (const { group, name, named } of extraModules) {
    if (group) (packages[group] ??= []).push(name);
    if (named) enumExports.add(name);
  }
  put('lib-esm/package.json', JSON.stringify({
    type: 'module', sideEffects: ['./openfl/utils/AssetLibrary.js'],
  }, null, 2) + '\n');
  const esmRoot = [];
  const rootExports = [];
  const declarations = new Set();
  const esmDeclarations = new Set();
  const externs = new Set();
  for (const [group, names] of Object.entries(packages)) {
    const groupPath = group.replaceAll('.', '/');
    const nested = groupPath !== group;
    const up = '../'.repeat(groupPath.split('/').length - 1);
    const declarationNames = names.filter(name => hasDeclaration(`lib/openfl/${groupPath}/${name}.d.ts`) ||
      (group === 'utils' && Object.hasOwn(utilityDeclarations, name)));
    const textureExports = group === 'display3D' ? 'export * as textures from "./textures/index.js";\n' : '';
    put(`lib/openfl/${groupPath}/index.js`, `module.exports = require('${up}../../../dist/openfl.min.js').${group};\n`);
    put(`lib/openfl/${groupPath}/index.d.ts`, declarationNames.map(name => `export { default as ${name} } from "./${name}";`).join('\n') + '\n' + textureExports);
    if (!nested) rootExports.push(`export * as ${group} from "./${group}";`, `export * from "./${group}";`);
    if (!nested) esmRoot.push(`export * as ${group} from "./${group}/index.js";`, `export * from "./${group}/index.js";`);
    put(`lib-esm/openfl/${groupPath}/index.js`, names.map(name => `export { default as ${name} } from "./${name}.js";`).join('\n') + '\n' + textureExports);
    put(`lib-esm/openfl/${groupPath}/index.d.ts`, declarationNames.map(name => `export { default as ${name} } from "./${name}.js";`).join('\n') + '\n' + textureExports);
    for (const name of names) {
      const subpath = `${groupPath}/${name}`;
      const generatedPath = name === 'ByteArray' ? `${group}/ByteArrayData` : subpath;
      if (enumExports.has(name)) {
        put(`lib/openfl/${subpath}.js`, `Object.defineProperty(exports, "__esModule", { value: true });
exports.${name} = exports.default = require('${up}../../../dist/openfl.min.js').${group}.${name};\n`);
      } else {
        put(`lib/openfl/${subpath}.js`, `module.exports = require('${up}../../_gen/openfl/${generatedPath}.js');\n`);
      }
      put(`lib/_gen/openfl/${generatedPath}.js`, `Object.defineProperty(exports, "__esModule", { value: true });
exports.default = require('${up}../../../../dist/openfl.min.js').${group}.${name};\n`);
      const runtimeModule = runtimeOwner(group, name);
      put(`lib-esm/_gen/openfl/${generatedPath}.js`, `import api from "${up}../../${runtimeModule}.js";
export default api.${group}.${name};
`);
      put(`lib-esm/openfl/${subpath}.js`, `export { default${enumExports.has(name) ? `, default as ${name}` : ''} } from "${up}../../_gen/openfl/${generatedPath}.js";\n`);
      if (group === 'utils' && Object.hasOwn(utilityDeclarations, name)) {
        for (const directory of ['lib', 'lib-esm']) {
          put(`${directory}/openfl/${subpath}.d.ts`, utilityDeclarations[name] + '\n');
        }
      } else if (declarationNames.includes(name)) {
        copyEsmDeclarations(`lib/openfl/${subpath}.d.ts`, esmDeclarations);
        copyDeclarations(`lib/openfl/${subpath}.d.ts`, declarations);
      }
      if (hasDeclaration(`lib/openfl/${subpath}.as`)) copyAs3(`lib/openfl/${subpath}.as`, externs);
    }
  }
  for (const { group, name } of extraModules.filter(module => !module.group)) {
    put(`lib/openfl/${name}.js`, `exports.default = require("../../dist/openfl.min.js").${name};
`);
    put(`lib-esm/openfl/${name}.js`, `import api from "../_gen/public_extras.js";
export default api.${name};
`);
    rootExports.push(`export { default as ${name} } from "./${name}";`);
    esmRoot.push(`export { default as ${name} } from "./${name}.js";`);
  }
  for (const filename of publishedModules(referenceModules, '.d.ts')) {
    if (path.basename(filename) === 'index.d.ts') {
      const group = path.dirname(filename).split(path.sep).join('.');
      if (group === '.' || Object.hasOwn(packages, group)) continue;
    }
    copyDeclarations('lib/openfl/' + filename, declarations);
    copyEsmDeclarations('lib/openfl/' + filename, esmDeclarations);
  }
  put('lib/openfl/Lib.js', 'Object.defineProperty(exports, "__esModule", { value: true });\nexports.default = require("../../dist/openfl.min.js").Lib;\n');
  put('lib-esm/openfl/Lib.js', 'import api from "../_gen/display.js";\nexport default api.Lib;\n');
  copyDeclarations('lib/openfl/Lib.d.ts', declarations);
  copyEsmDeclarations('lib/openfl/Lib.d.ts', esmDeclarations);
  copyAs3('lib/openfl/Lib.as', externs);
  rootExports.push('export { default as Lib } from "./Lib";', 'export { default as Assets } from "./utils/Assets";');
  esmRoot.push('export { default as Lib } from "./Lib.js";', 'export { default as Assets } from "./utils/Assets.js";');
  put('lib/openfl/Vector.js', "module.exports = require('../_gen/openfl/Vector.js');\n");
  put('lib/_gen/openfl/Vector.js', `Object.defineProperty(exports, "__esModule", { value: true });
exports.default = require('../../../dist/openfl.min.js').Vector;\n`);
  put('lib-esm/_gen/openfl/Vector.js', 'import api from "../core.js";\nexport default api.Vector;\n');
  put('lib-esm/openfl/Vector.js', 'export { default } from "../_gen/openfl/Vector.js";\n');
  copyEsmDeclarations('lib/openfl/Vector.d.ts', esmDeclarations);
  esmRoot.push('export { default as Vector } from "./Vector.js";');
  put('lib-esm/openfl/index.js', esmRoot.join('\n') + '\n');
  put('lib-esm/openfl/index.d.ts', esmRoot.join('\n') + '\n');
  put('lib/path-mapping.js', `const path = require("node:path");
module.exports = function() {
  return Object.fromEntries(Object.entries(${JSON.stringify({
    'openfl$': 'openfl', ...Object.fromEntries(Object.keys(packages).map(group => group.replaceAll('.', '/')).map(group => [`openfl/${group}`, `openfl/${group}`])),
    'openfl/Lib': 'openfl/Lib', 'openfl/Vector': 'openfl/Vector',
  }, null, 2)}).map(([name, target]) => [name, path.join(__dirname, target)]));
};
`);
  copyDeclarations('lib/openfl/Vector.d.ts', declarations);
  copyAs3('lib/openfl/Vector.as', externs);
  copyAs3('lib/openfl/events/IEventDispatcher.as', externs);
  for (const dependency of ['net/IDynamicPropertyOutput', 'net/IDynamicPropertyWriter', 'utils/Future', 'utils/IDataInput', 'utils/IDataOutput']) {
    copyAs3(`lib/openfl/${dependency}.as`, externs);
  }
  rootExports.push('export { default as Vector } from "./Vector";');
  put('lib/openfl/index.js', "module.exports = require('../../dist/openfl.min.js');\n");
  put('lib/openfl/index.d.ts', rootExports.join('\n') + '\n');
  writeHaxeExterns();
  copy('LICENSE.md');
  copy('bin/openfl.js');
  copy('bin/tools.js');
  chmodSync(path.join(output, 'bin/openfl.js'), 0o755);
  put('THIRD_PARTY_NOTICES.md', readFileSync(path.join(root, 'THIRD_PARTY_NOTICES.md')));
  const { name, version, description, keywords, homepage, bugs, license, contributors, repository, main, types: declarationEntry, sideEffects } = manifest;
  put('package.json', JSON.stringify({
    name, version, description, keywords, homepage, bugs, license, contributors, repository,
    main, types: declarationEntry, sideEffects,
    bin: { openfl: 'bin/openfl.js', openfljs: 'bin/openfl.js' },
    dependencies: { 'jpeg-js': '^0.4.4', pako: manifest.dependencies.pako },
    files: ['bin', 'dist', 'lib', 'lib-esm', 'LICENSE.md', 'THIRD_PARTY_NOTICES.md'],
  }, null, 2) + '\n');
  put('dist/geom.mjs', 'export * from "../lib-esm/openfl/geom/index.js";\n');
  put('dist/byte-array.mjs', 'export { default, default as ByteArray } from "../lib-esm/openfl/utils/ByteArray.js";\n');
  put('dist/geom.d.mts', 'export * from "../lib-esm/openfl/geom/index.js";\n');
  put('dist/byte-array.d.mts', 'export { default, default as ByteArray } from "../lib-esm/openfl/utils/ByteArray.js";\n');
  mkdirSync(path.join(temporary, 'node_modules'));
  symlinkSync(output, path.join(temporary, 'node_modules/openfl'), 'junction');
  for (const [name, source] of Object.entries({
    geom: "import { Point } from 'openfl/lib-esm/openfl/geom/index.js'; console.log(new Point(3, 4).length);",
    'byte-array': "import ByteArray from 'openfl/lib-esm/openfl/utils/ByteArray.js'; console.log(new ByteArray().length);",
    combined: "import { Point } from 'openfl/lib-esm/openfl/geom/index.js'; import ByteArray from 'openfl/lib-esm/openfl/utils/ByteArray.js'; console.log(new Point(3, 4).length, new ByteArray().length);",
    // Media and input bind the lime runtime's Lime and leave display out (review-d7e1b0a3)
    sound: "import Sound from 'openfl/lib-esm/openfl/media/Sound.js'; console.log(new Sound());",
    keyboard: "import Keyboard from 'openfl/lib-esm/openfl/ui/Keyboard.js'; console.log(Keyboard.A);",
    // A display consumer (reported), and a typical app's display, text, sound and input (budgeted; review-0a67f77e)
    sprite: "import Sprite from 'openfl/lib-esm/openfl/display/Sprite.js'; console.log(new Sprite());",
    typical: "import Sprite from 'openfl/lib-esm/openfl/display/Sprite.js'; import TextField from 'openfl/lib-esm/openfl/text/TextField.js'; import Sound from 'openfl/lib-esm/openfl/media/Sound.js'; import Keyboard from 'openfl/lib-esm/openfl/ui/Keyboard.js'; console.log(new Sprite(), new TextField(), new Sound(), Keyboard.A);",
  })) {
    const result = await build({
      stdin: { contents: source, resolveDir: temporary }, bundle: true, write: false, minify: true, metafile: true,
    });
    const modules = Object.entries(Object.values(result.metafile.outputs)[0].inputs)
      .filter(([, input]) => input.bytesInOutput > 0).map(([filename]) => filename);
    const usedRuntime = module => modules.some(filename => filename.endsWith(`/lib-esm/_gen/${module}.js`));
    assertConsumer(name, usedRuntime);
    const bytes = result.outputFiles[0].contents;
    const gzip = gzipSync(bytes).length;
    const budget = {
      geom: { bytes: 40_000, gzip: 10_000 },
      'byte-array': { bytes: 170_000, gzip: 46_000 },
      // Below the single-runtime bundle every import loaded before the lime runtime (2,044,606 minified, 512,964 gzipped
      // for the typical app), with Sound and Keyboard leaving display out (review-78c6f101)
      sound: { bytes: 540_000, gzip: 135_000 },
      keyboard: { bytes: 520_000, gzip: 127_000 },
      typical: { bytes: 1_900_000, gzip: 480_000 },
    }[name];
    if (budget && (bytes.length > budget.bytes || gzip > budget.gzip)) {
      throw new Error(`${name} consumer exceeds its budget: ${bytes.length} minified bytes, ${gzip} gzipped`);
    }
    reports[`consumer-${name}`] = { bytes: bytes.length, gzip, metafile: result.metafile };
  }
  put('bundle-report.json', JSON.stringify(reports, null, 2) + '\n');
  console.log(`Built OpenFL npm package in ${output}`);
} finally {
  rmSync(temporary, { recursive: true, force: true });
}

/**
  The Lime classes with state in a generated bundle, each with the instance and static members the bundle has: what the
  lime runtime keeps of each, so a runtime that binds one finds every member it uses. Module-private and generated types
  are left out, as a type path cannot name them.
**/
function classMembers(source, include) {
  const types = new Map([...source.matchAll(/^var \$(\w+) = \$hxClasses\["([\w.]+)"\]/gmu)].map(([, variable, type]) => [variable, type]));
  const generated = new Set(['__name__', '__super__', '__interfaces__', '__properties__', '__isInterface__', '__meta__', '__class__', '__rtti']);
  const members = new Map();
  // A reserved word is assigned by its string ($Type["typeof"] = ...)
  for (const [, variable, prototype, dotted, quoted] of source.matchAll(/^\$(\w+)(\.prototype)?(?:\.(\w+)|\["(\w+)"\]) = /gmu)) {
    const field = dotted ?? quoted;
    const type = types.get(variable);
    if (!type || generated.has(field) || !include(type)) continue;
    if (!members.has(type)) members.set(type, { instance: new Set(), statics: new Set() });
    members.get(type)[prototype ? 'instance' : 'statics'].add(field);
  }
  for (const type of new Set(types.values())) {
    if (!members.has(type) && include(type)) {
      members.set(type, { instance: new Set(), statics: new Set() });
    }
  }
  return members;
}

/**
  Whether a Lime class can be bound by its type path: one declared in its own module (`lime/src/<path>.hx`), not a
  module's secondary or private types
**/
function limeTypeBindable(type) {
  return existsSync(path.join(root, 'lime/src', `${type.replaceAll('.', '/')}.hx`));
}

/**
  The $-prefixed names a generated JavaScript file uses without declaring or importing them, with the line of each first
  use. Strings, template literals, regular expressions and comments are skipped; declarations are var, let, const,
  function and class, function, catch and arrow parameters, and import bindings. For unminified output only.
**/
function undeclaredIdentifiers(source) {
  const text = codeOnly(source);
  const declared = new Set();
  for (const [, name] of text.matchAll(/\b(?:var|let|const|function|class)\s+(\$[\w$]*)/gu)) declared.add(name);
  for (const [, list] of text.matchAll(/(?:function\s*[\w$]*|catch)\s*\(([^)]*)\)/gu)) {
    for (const [name] of list.matchAll(/\$[\w$]*/gu)) declared.add(name);
  }
  for (const [, list] of text.matchAll(/\(([^()]*)\)\s*=>/gu)) {
    for (const [name] of list.matchAll(/\$[\w$]*/gu)) declared.add(name);
  }
  for (const [, name] of text.matchAll(/(?<![\w$.])(\$[\w$]*)\s*=>/gu)) declared.add(name);
  for (const [, list] of text.matchAll(/^import\s+([^;]*?)\s+from\s/gmu)) {
    for (const [name] of list.matchAll(/\$[\w$]*/gu)) declared.add(name);
  }
  const named = new Map();
  for (const match of text.matchAll(/(?<![\w$.])(\$[\w$]*)/gu)) {
    const name = match[1];
    if (name === '$' || declared.has(name) || named.has(name)) continue;
    // An object key ({ $x: 1 }) is not a reference
    if (/^\s*:/u.test(text.slice(match.index + name.length)) && /[{,]\s*$/u.test(text.slice(Math.max(0, match.index - 40), match.index))) continue;
    named.set(name, text.slice(0, match.index).split('\n').length);
  }
  return named;
}

/** JavaScript source with strings, template literals, regular expressions and comments blanked (lines kept) **/
function codeOnly(source) {
  let out = '';
  let i = 0;
  while (i < source.length) {
    const c = source[i];
    const next = source[i + 1];
    if (c === '/' && next === '/') {
      while (i < source.length && source[i] !== '\n') { out += ' '; i++; }
    } else if (c === '/' && next === '*') {
      while (i < source.length && !(source[i] === '*' && source[i + 1] === '/')) { out += source[i] === '\n' ? '\n' : ' '; i++; }
      out += '  ';
      i += 2;
    } else if (c === '/' && /(?:^|[(,=:[!&|?{};+\-*%<>~^]|\breturn|\btypeof)\s*$/u.test(out.slice(-40))) {
      // A regular expression literal: to its closing slash, past escapes and character classes
      out += c;
      i++;
      let inClass = false;
      while (i < source.length && (inClass || source[i] !== '/') && source[i] !== '\n') {
        if (source[i] === '\\') { out += '  '; i += 2; continue; }
        if (source[i] === '[') inClass = true;
        else if (source[i] === ']') inClass = false;
        out += ' ';
        i++;
      }
      out += '/';
      i++;
    } else if (c === '"' || c === "'" || c === '`') {
      out += c;
      i++;
      while (i < source.length && source[i] !== c) {
        if (source[i] === '\\') { out += '  '; i += 2; continue; }
        out += source[i] === '\n' ? '\n' : ' ';
        i++;
      }
      out += c;
      i++;
    } else {
      out += c;
      i++;
    }
  }
  return out;
}

/** A call into core compared with a runtime's own enum constant ($ValueType.TObject), either way round **/
function crossedEnumPattern(variable) {
  return new RegExp(String.raw`openflCore_\w+(?:\.\w+)+\([^;\n]*\)\s*[!=]==?\s*\$${variable}\.|\$${variable}\.\w+\s*[!=]==?\s*openflCore_`, 'u');
}

/**
  Whether core's class can be bound by its type path: one declared in its own module, in the Haxe standard library
  (with its JavaScript overrides), OpenFL, Lime, Flight's bindings or this build's own sources
**/
function sharedTypeBindable(type) {
  const file = `${type.replaceAll('.', '/')}.hx`;
  return [path.join(haxeStd, 'js/_std'), haxeStd, path.join(root, 'openfl/src'), path.join(root, 'lime/src'), path.join(flight, 'lib')]
    .some(directory => existsSync(path.join(directory, file)));
}

/** Whether a Lime class keeps state: an __init__, or a static var or final that is not inline, in its module **/
function limeTypeHasState(type) {
  const parts = type.split('.');
  // A module's sub-type (lime.app._Event_Void, an enum abstract's _Impl_) is read from its module file
  for (let length = parts.length; length > 1; length--) {
    const filename = path.join(root, 'lime/src', ...parts.slice(0, length)) + '.hx';
    if (!existsSync(filename)) continue;
    const source = readFileSync(filename, 'utf8').replace(/\/\*[\s\S]*?\*\//gu, '').replace(/\/\/[^\n]*/gu, '');
    return /\bfunction\s+__init__\b/u.test(source) || /^\s*(?:@:[\w.]+(?:\([^)]*\))?\s+)*(?:(?:public|private|@:noCompletion)\s+)*static\s+(?:(?:public|private)\s+)?(?:var|final)\b/mu.test(source);
  }
  return false;
}

function assertConsumer(name, usedRuntime) {
  if (name === 'sprite' || name === 'typical') {
    if (!['core', 'geometry-2d', 'lime', 'input', 'media', 'display'].every(usedRuntime)) {
      throw new Error(`The ${name} consumer is missing a runtime it needs`);
    }
    return;
  }
  if (name === 'sound' || name === 'keyboard') {
    const own = name === 'sound' ? 'media' : 'input';
    if (!usedRuntime('lime') || !usedRuntime(own) || ['display', 'font', 'public_extras', name === 'sound' ? 'input' : 'media'].some(usedRuntime)) {
      throw new Error(`Unexpected ESM runtime modules in the ${name} consumer`);
    }
    return;
  }
  if (['display', 'font', 'geometry-3d', 'lime', 'input', 'media', 'public_extras'].some(usedRuntime) || usedRuntime('geometry-2d') !== (name !== 'byte-array') || usedRuntime('core') !== (name !== 'geom')) {
    throw new Error(`Unexpected ESM runtime modules in the ${name} consumer`);
  }
}

function copyAs3(filename, seen) {
  if (seen.has(filename)) return;
  seen.add(filename);
  const source = readDeclaration(filename, as3Overrides);
  put(filename, source);
  const declarations = source.replace(/\/\*[\s\S]*?\*\/|\/\/[^\n]*/gu, '');
  const qualified = [...declarations.matchAll(/\bopenfl(?:\.\w+)+/gu)]
    .map(([name]) => 'lib/' + name.replaceAll('.', '/') + '.as');
  const local = [...declarations.matchAll(/\b[A-Z][\w]+\b/gu)]
    .map(([name]) => path.join(path.dirname(filename), name + '.as'));
  for (const dependency of new Set([...qualified, ...local])) {
    if (hasDeclaration(dependency)) copyAs3(dependency, seen);
  }
}

function copyEsmDeclarations(filename, seen) {
  if (seen.has(filename)) return;
  seen.add(filename);
  const source = readDeclaration(filename, declarationOverrides);
  const esModule = source.replace(/(\bfrom\s+)(["'])(\.\.?\/[^"']+)\2/gu, (_, keyword, quote, specifier) => {
    const target = relativeDeclaration(filename, specifier);
    if (target) copyEsmDeclarations(target.file, seen);
    return keyword + quote + (target?.specifier ?? specifier) + quote;
  });
  const name = path.basename(filename, '.d.ts');
  const declaration = esModule.match(/export default (openfl(?:\.\w+)+);/u)?.[1];
  const named = enumExports.has(name) && declaration ? `\nexport import ${name} = ${declaration};\n` : '';
  put(filename.replace(/^lib\//u, 'lib-esm/'), esModule + named);
}

function run(command, args, cwd) {
  const result = spawnSync(command, args, { cwd, encoding: 'utf8', maxBuffer: 32 * 1024 * 1024 });
  if (result.status !== 0) throw new Error(`${command} failed\n${result.error ?? ''}${result.stdout ?? ''}${result.stderr ?? ''}`);
  return result.stdout;
}

function put(filename, content) {
  const dest = path.join(output, filename);
  mkdirSync(path.dirname(dest), { recursive: true });
  writeFileSync(dest, content);
}

function copy(filename) {
  const dest = path.join(output, filename);
  mkdirSync(path.dirname(dest), { recursive: true });
  copyFileSync(path.join(reference, filename), dest);
}

function copyDeclarations(filename, seen) {
  if (seen.has(filename)) return;
  seen.add(filename);
  const source = readDeclaration(filename, declarationOverrides);
  put(filename, source);
  for (const [, specifier] of source.matchAll(/\bfrom\s+["'](\.\.?\/[^"']+)["']/gu)) {
    const target = relativeDeclaration(filename, specifier);
    if (target) copyDeclarations(target.file, seen);
  }
}

function relativeDeclaration(filename, specifier) {
  const stem = specifier.replace(/\.js$/u, '');
  const directory = path.dirname(filename);
  const file = path.normalize(path.join(directory, stem + '.d.ts'));
  if (hasDeclaration(file)) return { file, specifier: stem + '.js' };
  const barrel = path.normalize(path.join(directory, stem, 'index.d.ts'));
  if (existsSync(path.join(reference, barrel))) return { file: barrel, specifier: stem + '/index.js' };
  return null;
}

// The published Haxe externs, completed against the OpenFL 9.5.2 public API and the built bundle. The npm route stays on
// OpenFL 9.5.x until openfl-js publishes 9.6.0, so its snapshot is the one captured from stock 9.5.3, not the Haxe
// route's 9.6.0 snapshot.
function writeHaxeExterns() {
  const published = new Map(haxeExterns(path.join(reference, 'lib/openfl')).map(filename => [filename, readDeclaration(filename, haxeOverrides)]));
  const snapshot = JSON.parse(readFileSync(path.join(root, 'test/fixtures/openfl-9.5.3-public-api.json'), 'utf8')).profiles.javascript;
  const declarations = snapshot.declarations;
  const modules = moduleTypes(path.join(output, 'lib/openfl'));
  // Every snapshot abstract's members, so an enum generated for a module or a reference has its openfljs values.
  const generatedEnums = Object.keys(declarations).filter(type => /^(?:enum )?abstract\b/u.test(declarations[type][0]))
    .flatMap(type => Object.keys(declarations).filter(key => key.startsWith(type + '.') && !key.slice(type.length + 1).includes('.')));
  const values = probeConstants([...constantNames(published), ...generatedEnums]);
  const openfl = createRequire(import.meta.url)(path.join(output, 'dist/openfl.min.js'));
  // Each enum module holds the values the runtime stores and compares, as the openfljs build defines them.
  const enumMismatches = [];
  for (const type of modules.filter(type => /^(?:enum )?abstract\b/u.test(declarations[type]?.[0] ?? ''))) {
    const parts = type.split('.').slice(1);
    const exported = parts.reduce((object, part) => object?.[part], openfl) ?? openfl[parts.at(-1)];
    if (!exported || typeof exported !== 'object') continue;
    for (const [name, value] of Object.entries(exported)) {
      const expected = values.get(`${type}.${name}`);
      if (expected !== undefined && expected !== value) enumMismatches.push(`${type}.${name}: module ${JSON.stringify(value)}, runtime ${JSON.stringify(expected)}`);
    }
  }
  if (enumMismatches.length) throw new Error(`Enum modules disagree with the runtime:\n${enumMismatches.join('\n')}`);
  const { externs, report, errors } = completeExterns({
    externs: published, declarations, secondaryTypes: snapshot.secondaryTypes, openfl, modules, values,
    handled: new Set(['openfl.utils.ByteArray']),
  });
  if (errors.length) throw new Error(`Haxe externs:\n${errors.join('\n')}`);
  externs.set('lib/openfl/utils/ByteArray.hx', byteArrayModule(externs.get('lib/openfl/utils/ByteArray.hx'), openfl));
  externs.set('lib/openfl/Vector.hx', vectorModule(externs.get('lib/openfl/Vector.hx')));
  externs.set('lib/openfl/utils/Dictionary.hx', dictionaryModule(externs.get('lib/openfl/utils/Dictionary.hx')));
  for (const [filename, source] of externs) put(filename, source);
  // Every extern module must type-check; the published BitmapFilterShader module declares a type of another package.
  run(process.env.HAXE_COMMAND ?? 'haxe', ['-cp', path.join(output, 'lib'), '--macro', "include('openfl', true, ['openfl.filters.BitmapFilterShader'])",
    '-D', 'html5', '-js', path.join(temporary, 'externs-check.js'), '--no-output'], temporary);
  // Beside the package, not in it: what the completion changed, for review.
  writeFileSync(path.join(path.dirname(output), 'haxe-externs-report.json'), JSON.stringify(report, null, 2) + '\n');
  console.log(`Haxe externs: ${report.added.length} members added, ${report.replaced.length} replaced, ${report.removed.length} removed, `
    + `${report.constants.length} constants corrected, ${report.generated.length} types generated`);
}

// The openfljs value of each named constant, from a probe compiled with the bundle's defines.
function probeConstants(names) {
  const directory = mkdtempSync(path.join(os.tmpdir(), 'openfl-npm-constants-'));
  try {
    writeFileSync(path.join(directory, 'ConstProbe.hx'), constantProbeSource);
    writeFileSync(path.join(directory, 'names.json'), JSON.stringify(names));
    const values = path.join(directory, 'values.json');
    run(process.env.HAXE_COMMAND ?? 'haxe', [
      ...npmHaxeArgs(flight, [directory]),
      '-D', `const_probe_names=${path.join(directory, 'names.json')}`, '-D', `const_probe_out=${values}`,
      '-main', 'ConstProbe', '-js', path.join(directory, 'probe.js'), '--no-output',
    ], directory);
    return new Map(Object.entries(JSON.parse(readFileSync(values, 'utf8'))));
  } finally {
    rmSync(directory, { recursive: true, force: true });
  }
}

function moduleTypes(directory, prefix = 'openfl') {
  return readdirSync(directory, { withFileTypes: true }).flatMap(entry => entry.isDirectory()
    ? moduleTypes(path.join(directory, entry.name), `${prefix}.${entry.name}`)
    : entry.name.endsWith('.js') && entry.name !== 'index.js' ? [`${prefix}.${entry.name.slice(0, -3)}`] : []);
}

function haxeExterns(directory) {
  return readdirSync(directory, { withFileTypes: true }).flatMap(entry => {
    const file = path.join(directory, entry.name);
    if (entry.isDirectory()) return haxeExterns(file);
    return entry.name.endsWith('.hx') ? [path.relative(reference, file)] : [];
  }).sort();
}

function hasDeclaration(filename) {
  return shimDeclarations.has(filename) || existsSync(path.join(reference, filename));
}

function readDeclaration(filename, overrides) {
  let source = shimDeclarations.get(filename) ?? readFileSync(path.join(reference, filename), 'utf8');
  for (const override of overrides.get(filename) ?? []) source = source.replace(...override);
  return source;
}
