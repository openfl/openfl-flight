#if npm_esm_lime
/**
	The lime runtime: Lime's classes for the page, compiled once. The other ESM runtimes bind its classes with state
	(scripts/npm/build.mjs), so a page has one Lime, as with stock's one bundle: one Application.current, window host,
	gamepad list and font registry. It names no OpenFL class (lime.ui.Window's Stage is a type only here).
**/
class OpenFLNpm {
	public static var api(default, null):Dynamic;

	public static function main():Void {
		// The roots build.mjs lists (limeRuntimeTypes); reflection makes Haxe emit its class table, which this runtime exports
		NpmLime.roots();
		Type.resolveClass("lime.app.Application");
		final classes:haxe.DynamicAccess<Dynamic> = js.Syntax.code("typeof $hxClasses === \"undefined\" ? {} : $hxClasses");
		final lime:haxe.DynamicAccess<Dynamic> = {};
		for (name in classes.keys()) if (StringTools.startsWith(name, "lime.")) lime[name] = classes[name];
		// Shared with the other runtimes' class tables (openfl.utils._internal.JsClassReflection, which keeps the
		// first runtime's class for a name), so Type.resolveClass finds Lime's classes from this runtime
		final registry:haxe.DynamicAccess<Dynamic> = js.Syntax.code("globalThis[Symbol.for(\"openfl.classes\")] || (globalThis[Symbol.for(\"openfl.classes\")] = Object.create(null))");
		for (name in lime.keys()) if (!registry.exists(name)) registry[name] = lime[name];
		api = {__lime: lime};
	}
}
#else
import openfl.desktop.ClipboardFormats;
import openfl.desktop.ClipboardTransferMode;
import openfl.globalization.LastOperationStatus;
import openfl.security.CertificateStatus;

#if !npm_esm_compat_enums
#if (npm_esm_display || (!npm_geometry_2d && !npm_esm_geometry_3d && !npm_esm_core && !npm_esm_font && !npm_esm_input && !npm_esm_media))
import openfl.Lib;
import openfl.display.Application;
import openfl.display.Bitmap;
import openfl.display.BlendMode;
import openfl.display.ShaderParameterType;
import openfl.display.Window;
import openfl.geom.ColorTransform;
import openfl.geom.Transform;
import openfl.display.BitmapData;
import openfl.display.DisplayObject;
import openfl.display.DisplayObjectContainer;
import openfl.display.DisplayObjectRenderer;
import openfl.display.OpenGLRenderer;
import openfl.display.MovieClip;
import openfl.display.CanvasRenderer;
import openfl.display.DOMRenderer;
import openfl.display.DisplayObjectShader;
import openfl.filters.BevelFilter;
import openfl.filters.BitmapFilter;
import openfl.filters.BitmapFilterType;
import openfl.filters.BlurFilter;
import openfl.filters.ColorMatrixFilter;
import openfl.filters.ConvolutionFilter;
import openfl.filters.DisplacementMapFilter;
import openfl.filters.DisplacementMapFilterMode;
import openfl.filters.DropShadowFilter;
import openfl.filters.GlowFilter;
import openfl.filters.ShaderFilter;
import openfl.display.Graphics;
import openfl.display.InteractiveObject;
import openfl.display.Loader;
import openfl.display.LoaderInfo;
import openfl.display.Shader;
import openfl.display.Shape;
import openfl.display.SimpleButton;
import openfl.display.Sprite;
import openfl.display.Stage;
import openfl.display.Stage3D;
import openfl.display3D.textures.CubeTexture;
import openfl.display3D.textures.RectangleTexture;
import openfl.display3D.textures.Texture;
import openfl.display3D.textures.TextureBase;
import openfl.display3D.textures.VideoTexture;
import openfl.display3D.Context3D;
import openfl.display3D.IndexBuffer3D;
import openfl.display3D.Program3D;
import openfl.display3D.VertexBuffer3D;
import openfl.display.Tile;
import openfl.display.TileContainer;
import openfl.display.Tilemap;
import openfl.display.Tileset;
import openfl.events.FocusEvent;
import openfl.events.KeyboardEvent;
import openfl.events.MouseEvent;
import openfl.events.RenderEvent;
import openfl.events.UncaughtErrorEvent;
import openfl.events.UncaughtErrorEvents;
import openfl.ui.Mouse;
import openfl.ui.MouseCursor;
import openfl.text.TextField;
import openfl.text.TextFormat;
#end
// The 2D geometry runtime loads only its own types: an imported class with a kept field or an __init__
// would otherwise be compiled into it as a second copy of core's class.
#if npm_geometry_2d
import openfl.geom.Matrix;
import openfl.geom.Point;
import openfl.geom.Rectangle;
#else
import openfl.desktop.Clipboard;
import openfl.events.Event;
#if (!npm_geometry_2d && !npm_esm_geometry_3d && !npm_esm_core && !npm_esm_font && !npm_esm_media && !npm_esm_display)
import openfl.events.GameInputEvent;
#end
import openfl.events.EventDispatcher;
import openfl.events.EventPhase;
import openfl.events.ErrorEvent;
import openfl.events.IOErrorEvent;
import openfl.events.ProgressEvent;
import openfl.events.TextEvent;
import openfl.events.TimerEvent;
import openfl.geom.Matrix;
import openfl.geom.Matrix3D;
import openfl.geom.Utils3D;
import openfl.geom.Point;
import openfl.geom.Rectangle;
import openfl.geom.Vector3D;
#if (!npm_geometry_2d && !npm_esm_geometry_3d && !npm_esm_core && !npm_esm_font && !npm_esm_input && !npm_esm_display)
import openfl.media.ID3Info;
import openfl.media.Sound;
import openfl.media.SoundChannel;
import openfl.media.SoundLoaderContext;
import openfl.media.SoundMixer;
import openfl.media.SoundTransform;
#end
import openfl.net.ObjectEncoding;
import openfl.net.URLRequest;
import openfl.net.URLRequestHeader;
import openfl.text.Font;
import openfl.text.FontStyle;
import openfl.text.FontType;
#if (!npm_geometry_2d && !npm_esm_geometry_3d && !npm_esm_core && !npm_esm_font && !npm_esm_media && !npm_esm_display)
import openfl.ui.Keyboard;
import openfl.ui.GameInput;
import openfl.ui.GameInputControl;
import openfl.ui.GameInputDevice;
import openfl.ui.Multitouch;
import openfl.ui.MultitouchInputMode;
#end
import openfl.utils.AssetManifest;
import openfl.utils.ByteArray.ByteArrayData;
import openfl.utils.CompressionAlgorithm;
import openfl.utils.Endian;
import openfl.utils.Timer;
import openfl.Vector.VectorData;
#end

#if (npm_esm_display || (!npm_geometry_2d && !npm_esm_geometry_3d && !npm_esm_core && !npm_esm_font && !npm_esm_input && !npm_esm_media))
import openfl.display.BitmapDataChannel;
import openfl.display.StageAlign;
import openfl.display.StageScaleMode;
import openfl.text.TextFormatAlign;
import openfl.display3D.Context3DBlendFactor;
import openfl.display3D.Context3DBufferUsage;
import openfl.display3D.Context3DClearMask;
import openfl.display3D.Context3DCompareMode;
import openfl.display3D.Context3DMipFilter;
import openfl.display3D.Context3DProfile;
import openfl.display3D.Context3DProgramFormat;
import openfl.display3D.Context3DProgramType;
import openfl.display3D.Context3DRenderMode;
import openfl.display3D.Context3DStencilAction;
import openfl.display3D.Context3DTextureFilter;
import openfl.display3D.Context3DTextureFormat;
import openfl.display3D.Context3DTriangleFace;
import openfl.display3D.Context3DVertexBufferFormat;
import openfl.display3D.Context3DWrapMode;
import openfl.utils.Assets;
import openfl.utils.AssetLibrary;
import openfl.utils.AGALMiniAssembler;
import openfl.net.NetStream;
import openfl.net.NetConnection;
import openfl.media.Video;
#end
#if !npm_geometry_2d
import openfl.events.AsyncErrorEvent;
import openfl.events.NetStatusEvent;
#end

#end

class OpenFLNpm {
	public static var api(default, null):Dynamic;

	public static function main():Void {
		// Share this runtime's class table, so Lib.getDefinitionByName in any runtime resolves its classes.
		openfl.utils._internal.JsClassReflection.registerClasses(js.Syntax.code("typeof $hxClasses === \"undefined\" ? null : $hxClasses"));
		#if npm_esm_public_extras
		api = NpmPublicModules.add({});
		#elseif npm_esm_compat_enums
		api = {
			desktop: {ClipboardFormats: clipboardFormatsExports(), ClipboardTransferMode: clipboardTransferModeExports()},
			globalization: {LastOperationStatus: lastOperationStatusExports()},
			security: {CertificateStatus: certificateStatusExports()}
		};
		#elseif npm_geometry_2d
		api = {geom: {Matrix: Matrix, Point: Point, Rectangle: Rectangle}};
		#elseif npm_esm_geometry_3d
		// Kept out of core so a consumer of core alone, such as ByteArray, does not carry 3D geometry. It shares
		// core's Vector, which Matrix3D constructs.
		exposeGeometry3D();
		api = {geom: {Matrix3D: Matrix3D, Utils3D: Utils3D, Vector3D: Vector3D}};
		#elseif npm_esm_font
		api = {text: fontExports()};
		#elseif npm_esm_input
		api = {events: {GameInputEvent: GameInputEvent}, ui: inputExports()};
		#elseif npm_esm_media
		api = {media: mediaExports()};
		#elseif npm_esm_display
		api = {
			Lib: Lib,
			desktop: {Clipboard: Clipboard},
			geom: {ColorTransform: ColorTransform, Transform: Transform},
			media: {Video: Video},
			net: {NetConnection: NetConnection, NetStream: NetStream},
			display: displayExports(),
			display3D: display3DExports(),
			filters: filterExports(),
			events: {FocusEvent: FocusEvent, KeyboardEvent: KeyboardEvent, MouseEvent: MouseEvent, RenderEvent: RenderEvent,
				UncaughtErrorEvent: UncaughtErrorEvent, UncaughtErrorEvents: UncaughtErrorEvents},
			ui: {Mouse: Mouse, MouseCursor: mouseCursorExports()},
			text: {TextField: TextField, TextFormat: TextFormat, TextFormatAlign: textAlignExports()},
			utils: {getTimer: Lib.getTimer, Assets: Assets, AssetLibrary: AssetLibrary, AGALMiniAssembler: AGALMiniAssembler}
		};
		#else
		#if !npm_esm_core
		exposeGeometry3D();
		#end

		api = {
			Vector: VectorData,
			#if !npm_esm_core
			desktop: {
				Clipboard: Clipboard,
				ClipboardFormats: clipboardFormatsExports(),
				ClipboardTransferMode: clipboardTransferModeExports()
			},
			globalization: {
				LastOperationStatus: lastOperationStatusExports()
			},
			security: {
				CertificateStatus: certificateStatusExports()
			},
			Lib: Lib,
			#end
			#if !npm_esm_core
			geom: {ColorTransform: ColorTransform, Matrix: Matrix, Matrix3D: Matrix3D, Point: Point, Rectangle: Rectangle, Transform: Transform, Utils3D: Utils3D, Vector3D: Vector3D},
			#end
			events: {
				AsyncErrorEvent: AsyncErrorEvent,
				NetStatusEvent: NetStatusEvent,
				ErrorEvent: ErrorEvent,
				Event: Event,
				EventDispatcher: EventDispatcher,
				#if !npm_esm_core
				GameInputEvent: GameInputEvent,
				FocusEvent: FocusEvent,
				KeyboardEvent: KeyboardEvent,
				MouseEvent: MouseEvent,
				RenderEvent: RenderEvent,
				UncaughtErrorEvent: UncaughtErrorEvent,
				UncaughtErrorEvents: UncaughtErrorEvents,
				#end
				EventPhase: {
					AT_TARGET: EventPhase.AT_TARGET,
					BUBBLING_PHASE: EventPhase.BUBBLING_PHASE,
					CAPTURING_PHASE: EventPhase.CAPTURING_PHASE
				},
				IOErrorEvent: IOErrorEvent,
				ProgressEvent: ProgressEvent,
				TextEvent: TextEvent,
				TimerEvent: TimerEvent
			},
			net: {
				#if !npm_esm_core
				NetConnection: NetConnection, NetStream: NetStream,
				#end
				URLRequest: URLRequest, URLRequestHeader: URLRequestHeader,
				ObjectEncoding: {
					AMF0: ObjectEncoding.AMF0,
					AMF3: ObjectEncoding.AMF3,
					HXSF: ObjectEncoding.HXSF,
					JSON: ObjectEncoding.JSON,
					DEFAULT: ObjectEncoding.DEFAULT
				}
			},
			#if !npm_esm_core
			text: fontExports(),
			media: mediaExports(),
			display: displayExports(),
			display3D: display3DExports(),
			filters: filterExports(),
			#end
			#if !npm_esm_core
			ui: inputExports(),
			#end
			utils: {
				#if !npm_esm_core
				getTimer: Lib.getTimer, Assets: Assets, AssetLibrary: AssetLibrary, AGALMiniAssembler: AGALMiniAssembler,
				#end
				AssetManifest: AssetManifest,
				ByteArray: ByteArrayData,
				CompressionAlgorithm: {
					DEFLATE: CompressionAlgorithm.DEFLATE,
					LZMA: CompressionAlgorithm.LZMA,
					ZLIB: CompressionAlgorithm.ZLIB
				},
				Endian: {BIG_ENDIAN: Endian.BIG_ENDIAN, LITTLE_ENDIAN: Endian.LITTLE_ENDIAN},
				Timer: Timer
			}
		};
		#if npm_public_extras
		api = NpmPublicModules.add(api);
		#end
		#end
		// Public classes this runtime owns beyond its fixed exports (generated by scripts/npm/build.mjs).
		api = NpmOwned.add(api);
		#if npm_esm_core
		// Core's Haxe classes (the standard library, OpenFL's and Lime's internals), which every later runtime binds
		// rather than compiling a copy (NpmCore, generated by scripts/npm/build.mjs)
		Reflect.setField(api, "__core", NpmCore.table());
		#end
	}
	#if (!npm_esm_compat_enums && !npm_geometry_2d && (npm_esm_geometry_3d || !npm_esm_core))
	private static function exposeGeometry3D():Void
	{
		NpmProperties.expose(openfl.geom.Matrix3D);
		NpmProperties.expose(openfl.geom.Vector3D);
		js.Syntax.code("Object.defineProperty({0}, 'X_AXIS', { get: {1} })", Vector3D, () -> Vector3D.X_AXIS);
		js.Syntax.code("Object.defineProperty({0}, 'Y_AXIS', { get: {1} })", Vector3D, () -> Vector3D.Y_AXIS);
		js.Syntax.code("Object.defineProperty({0}, 'Z_AXIS', { get: {1} })", Vector3D, () -> Vector3D.Z_AXIS);
	}
	#end

	private static function clipboardFormatsExports():Dynamic return {
		HTML_FORMAT: ClipboardFormats.HTML_FORMAT,
		RICH_TEXT_FORMAT: ClipboardFormats.RICH_TEXT_FORMAT,
		TEXT_FORMAT: ClipboardFormats.TEXT_FORMAT
	};

	private static function clipboardTransferModeExports():Dynamic return {
		CLONE_ONLY: ClipboardTransferMode.CLONE_ONLY,
		CLONE_PREFERRED: ClipboardTransferMode.CLONE_PREFERRED,
		ORIGINAL_ONLY: ClipboardTransferMode.ORIGINAL_ONLY,
		ORIGINAL_PREFERRED: ClipboardTransferMode.ORIGINAL_PREFERRED
	};

	private static function lastOperationStatusExports():Dynamic return {
		BUFFER_OVERFLOW_ERROR: LastOperationStatus.BUFFER_OVERFLOW_ERROR,
		ERROR_CODE_UNKNOWN: LastOperationStatus.ERROR_CODE_UNKNOWN,
		ILLEGAL_ARGUMENT_ERROR: LastOperationStatus.ILLEGAL_ARGUMENT_ERROR,
		INDEX_OUT_OF_BOUNDS_ERROR: LastOperationStatus.INDEX_OUT_OF_BOUNDS_ERROR,
		INVALID_ATTR_VALUE: LastOperationStatus.INVALID_ATTR_VALUE,
		INVALID_CHAR_FOUND: LastOperationStatus.INVALID_CHAR_FOUND,
		MEMORY_ALLOCATION_ERROR: LastOperationStatus.MEMORY_ALLOCATION_ERROR,
		NO_ERROR: LastOperationStatus.NO_ERROR,
		NUMBER_OVERFLOW_ERROR: LastOperationStatus.NUMBER_OVERFLOW_ERROR,
		PARSE_ERROR: LastOperationStatus.PARSE_ERROR,
		PATTERN_SYNTAX_ERROR: LastOperationStatus.PATTERN_SYNTAX_ERROR,
		PLATFORM_API_FAILED: LastOperationStatus.PLATFORM_API_FAILED,
		TRUNCATED_CHAR_FOUND: LastOperationStatus.TRUNCATED_CHAR_FOUND,
		UNEXPECTED_TOKEN: LastOperationStatus.UNEXPECTED_TOKEN,
		UNSUPPORTED_ERROR: LastOperationStatus.UNSUPPORTED_ERROR,
		USING_DEFAULT_WARNING: LastOperationStatus.USING_DEFAULT_WARNING,
		USING_FALLBACK_WARNING: LastOperationStatus.USING_FALLBACK_WARNING
	};

	private static function certificateStatusExports():Dynamic return {
		EXPIRED: CertificateStatus.EXPIRED,
		INVALID: CertificateStatus.INVALID,
		INVALID_CHAIN: CertificateStatus.INVALID_CHAIN,
		NOT_YET_VALID: CertificateStatus.NOT_YET_VALID,
		PRINCIPAL_MISMATCH: CertificateStatus.PRINCIPAL_MISMATCH,
		REVOKED: CertificateStatus.REVOKED,
		TRUSTED: CertificateStatus.TRUSTED,
		UNKNOWN: CertificateStatus.UNKNOWN,
		UNTRUSTED_SIGNERS: CertificateStatus.UNTRUSTED_SIGNERS
	};

	#if !npm_esm_compat_enums
	#if (!npm_geometry_2d && !npm_esm_geometry_3d && !npm_esm_core && !npm_esm_input && !npm_esm_media && !npm_esm_display)
	private static function fontExports():Dynamic {
		return {
				Font: Font,
				#if !npm_esm_font
				TextField: TextField, TextFormat: TextFormat, TextFormatAlign: textAlignExports(),
				#end
				FontStyle: {BOLD: FontStyle.BOLD, BOLD_ITALIC: FontStyle.BOLD_ITALIC, ITALIC: FontStyle.ITALIC, REGULAR: FontStyle.REGULAR},
				FontType: {DEVICE: FontType.DEVICE, EMBEDDED: FontType.EMBEDDED, EMBEDDED_CFF: FontType.EMBEDDED_CFF}
			};
	}

	#end

	#if (!npm_geometry_2d && !npm_esm_geometry_3d && !npm_esm_core && !npm_esm_font && !npm_esm_media && !npm_esm_display)
	private static function inputExports():Dynamic {
		return {
				Keyboard: Keyboard,
				#if !npm_esm_input
				Mouse: Mouse, MouseCursor: mouseCursorExports(),
				#end
				GameInput: GameInput,
				GameInputControl: GameInputControl,
				GameInputDevice: GameInputDevice,
				Multitouch: Multitouch,
				MultitouchInputMode: {
					GESTURE: MultitouchInputMode.GESTURE, NONE: MultitouchInputMode.NONE, TOUCH_POINT: MultitouchInputMode.TOUCH_POINT
				}
			};
	}
	#end
	#if (!npm_geometry_2d && !npm_esm_geometry_3d && !npm_esm_core && !npm_esm_font && !npm_esm_input && !npm_esm_display)
	private static function mediaExports():Dynamic {
		return {ID3Info: ID3Info, Sound: Sound, SoundChannel: SoundChannel, SoundLoaderContext: SoundLoaderContext,
			SoundMixer: SoundMixer, SoundTransform: SoundTransform
			#if !npm_esm_media , Video: Video #end
		};
	}
	#end

	#if (npm_esm_display || (!npm_geometry_2d && !npm_esm_geometry_3d && !npm_esm_core && !npm_esm_font && !npm_esm_input && !npm_esm_media))
	private static function textAlignExports():Dynamic {
		return {
			CENTER: TextFormatAlign.CENTER,
			END: TextFormatAlign.END,
			JUSTIFY: TextFormatAlign.JUSTIFY,
			LEFT: TextFormatAlign.LEFT,
			RIGHT: TextFormatAlign.RIGHT,
			START: TextFormatAlign.START
		};
	}

	private static function display3DExports():Dynamic {
		NpmProperties.expose(openfl.display3D.Context3D);
		return {Context3D: Context3D, IndexBuffer3D: IndexBuffer3D, Program3D: Program3D, VertexBuffer3D: VertexBuffer3D,
			textures: {CubeTexture: CubeTexture, RectangleTexture: RectangleTexture, Texture: Texture, TextureBase: TextureBase, VideoTexture: VideoTexture},
			Context3DBlendFactor: {
				DESTINATION_ALPHA: Context3DBlendFactor.DESTINATION_ALPHA,
				DESTINATION_COLOR: Context3DBlendFactor.DESTINATION_COLOR,
				ONE: Context3DBlendFactor.ONE,
				ONE_MINUS_DESTINATION_ALPHA: Context3DBlendFactor.ONE_MINUS_DESTINATION_ALPHA,
				ONE_MINUS_DESTINATION_COLOR: Context3DBlendFactor.ONE_MINUS_DESTINATION_COLOR,
				ONE_MINUS_SOURCE_ALPHA: Context3DBlendFactor.ONE_MINUS_SOURCE_ALPHA,
				ONE_MINUS_SOURCE_COLOR: Context3DBlendFactor.ONE_MINUS_SOURCE_COLOR,
				SOURCE_ALPHA: Context3DBlendFactor.SOURCE_ALPHA,
				SOURCE_COLOR: Context3DBlendFactor.SOURCE_COLOR,
				ZERO: Context3DBlendFactor.ZERO
			},
			Context3DBufferUsage: {
				DYNAMIC_DRAW: Context3DBufferUsage.DYNAMIC_DRAW,
				STATIC_DRAW: Context3DBufferUsage.STATIC_DRAW
			},
			Context3DClearMask: {
				ALL: Context3DClearMask.ALL,
				COLOR: Context3DClearMask.COLOR,
				DEPTH: Context3DClearMask.DEPTH,
				STENCIL: Context3DClearMask.STENCIL
			},
			Context3DCompareMode: {
				ALWAYS: Context3DCompareMode.ALWAYS,
				EQUAL: Context3DCompareMode.EQUAL,
				GREATER: Context3DCompareMode.GREATER,
				GREATER_EQUAL: Context3DCompareMode.GREATER_EQUAL,
				LESS: Context3DCompareMode.LESS,
				LESS_EQUAL: Context3DCompareMode.LESS_EQUAL,
				NEVER: Context3DCompareMode.NEVER,
				NOT_EQUAL: Context3DCompareMode.NOT_EQUAL
			},
			Context3DMipFilter: {
				MIPLINEAR: Context3DMipFilter.MIPLINEAR,
				MIPNEAREST: Context3DMipFilter.MIPNEAREST,
				MIPNONE: Context3DMipFilter.MIPNONE
			},
			Context3DProfile: {
				BASELINE: Context3DProfile.BASELINE,
				BASELINE_CONSTRAINED: Context3DProfile.BASELINE_CONSTRAINED,
				BASELINE_EXTENDED: Context3DProfile.BASELINE_EXTENDED,
				STANDARD: Context3DProfile.STANDARD,
				STANDARD_CONSTRAINED: Context3DProfile.STANDARD_CONSTRAINED,
				STANDARD_EXTENDED: Context3DProfile.STANDARD_EXTENDED
			},
			Context3DProgramFormat: {
				AGAL: Context3DProgramFormat.AGAL,
				GLSL: Context3DProgramFormat.GLSL
			},
			Context3DProgramType: {
				FRAGMENT: Context3DProgramType.FRAGMENT,
				VERTEX: Context3DProgramType.VERTEX
			},
			Context3DRenderMode: {
				AUTO: Context3DRenderMode.AUTO,
				SOFTWARE: Context3DRenderMode.SOFTWARE
			},
			Context3DStencilAction: {
				DECREMENT_SATURATE: Context3DStencilAction.DECREMENT_SATURATE,
				DECREMENT_WRAP: Context3DStencilAction.DECREMENT_WRAP,
				INCREMENT_SATURATE: Context3DStencilAction.INCREMENT_SATURATE,
				INCREMENT_WRAP: Context3DStencilAction.INCREMENT_WRAP,
				INVERT: Context3DStencilAction.INVERT,
				KEEP: Context3DStencilAction.KEEP,
				SET: Context3DStencilAction.SET,
				ZERO: Context3DStencilAction.ZERO
			},
			Context3DTextureFilter: {
				ANISOTROPIC16X: Context3DTextureFilter.ANISOTROPIC16X,
				ANISOTROPIC2X: Context3DTextureFilter.ANISOTROPIC2X,
				ANISOTROPIC4X: Context3DTextureFilter.ANISOTROPIC4X,
				ANISOTROPIC8X: Context3DTextureFilter.ANISOTROPIC8X,
				LINEAR: Context3DTextureFilter.LINEAR,
				NEAREST: Context3DTextureFilter.NEAREST
			},
			Context3DTextureFormat: {
				BGR_PACKED: Context3DTextureFormat.BGR_PACKED,
				BGRA: Context3DTextureFormat.BGRA,
				BGRA_PACKED: Context3DTextureFormat.BGRA_PACKED,
				COMPRESSED: Context3DTextureFormat.COMPRESSED,
				COMPRESSED_ALPHA: Context3DTextureFormat.COMPRESSED_ALPHA,
				RGBA_HALF_FLOAT: Context3DTextureFormat.RGBA_HALF_FLOAT
			},
			Context3DTriangleFace: {
				BACK: Context3DTriangleFace.BACK,
				FRONT: Context3DTriangleFace.FRONT,
				FRONT_AND_BACK: Context3DTriangleFace.FRONT_AND_BACK,
				NONE: Context3DTriangleFace.NONE
			},
			Context3DVertexBufferFormat: {
				BYTES_4: Context3DVertexBufferFormat.BYTES_4,
				FLOAT_1: Context3DVertexBufferFormat.FLOAT_1,
				FLOAT_2: Context3DVertexBufferFormat.FLOAT_2,
				FLOAT_3: Context3DVertexBufferFormat.FLOAT_3,
				FLOAT_4: Context3DVertexBufferFormat.FLOAT_4
			},
			// The values Context3D compares against (the published module misspelled the mixed modes "_y").
			Context3DWrapMode: {
				CLAMP: Context3DWrapMode.CLAMP,
				CLAMP_U_REPEAT_V: Context3DWrapMode.CLAMP_U_REPEAT_V,
				REPEAT: Context3DWrapMode.REPEAT,
				REPEAT_U_CLAMP_V: Context3DWrapMode.REPEAT_U_CLAMP_V
			}
		};
	}

	private static function filterExports():Dynamic {
		NpmProperties.expose(openfl.filters.BevelFilter);
		NpmProperties.expose(openfl.filters.BlurFilter);
		NpmProperties.expose(openfl.filters.ColorMatrixFilter);
		NpmProperties.expose(openfl.filters.ConvolutionFilter);
		NpmProperties.expose(openfl.filters.DisplacementMapFilter);
		NpmProperties.expose(openfl.filters.DropShadowFilter);
		NpmProperties.expose(openfl.filters.GlowFilter);
		NpmProperties.expose(openfl.filters.ShaderFilter);
		return {
			BevelFilter: BevelFilter, BitmapFilter: BitmapFilter,
			BitmapFilterType: {FULL: BitmapFilterType.FULL, INNER: BitmapFilterType.INNER, OUTER: BitmapFilterType.OUTER},
			BlurFilter: BlurFilter, ColorMatrixFilter: ColorMatrixFilter, ConvolutionFilter: ConvolutionFilter,
			DisplacementMapFilter: DisplacementMapFilter,
			DisplacementMapFilterMode: {CLAMP: DisplacementMapFilterMode.CLAMP, COLOR: DisplacementMapFilterMode.COLOR,
				IGNORE: DisplacementMapFilterMode.IGNORE, WRAP: DisplacementMapFilterMode.WRAP},
			DropShadowFilter: DropShadowFilter, GlowFilter: GlowFilter, ShaderFilter: ShaderFilter
		};
	}

	private static function mouseCursorExports():Dynamic {
		return {ARROW: MouseCursor.ARROW, AUTO: MouseCursor.AUTO, BUTTON: MouseCursor.BUTTON,
			HAND: MouseCursor.HAND, IBEAM: MouseCursor.IBEAM};
	}

	private static function displayExports():Dynamic {
		NpmProperties.expose(openfl.net.NetConnection);
		NpmProperties.expose(openfl.net.NetStream);
		NpmProperties.expose(openfl.media.Video);
		NpmProperties.expose(openfl.geom.ColorTransform);
		NpmProperties.expose(openfl.geom.Transform);
		NpmProperties.expose(openfl.display.DisplayObject);
		NpmProperties.expose(openfl.display.InteractiveObject);
		NpmProperties.expose(openfl.display.DisplayObjectContainer);
		NpmProperties.expose(openfl.display.Stage);
		NpmProperties.expose(openfl.display.Stage3D);
		NpmProperties.expose(openfl.display.Sprite);
		NpmProperties.expose(openfl.display.Shape);
		NpmProperties.expose(openfl.display.Bitmap);
		NpmProperties.expose(openfl.display.BitmapData);
		NpmProperties.expose(openfl.display.Loader);
		NpmProperties.expose(openfl.display.LoaderInfo);
		NpmProperties.expose(openfl.display.MovieClip);
		NpmProperties.expose(openfl.display.SimpleButton);
		NpmProperties.expose(openfl.display.Shader);
		NpmProperties.expose(openfl.display.Tile);
		NpmProperties.expose(openfl.display.TileContainer);
		NpmProperties.expose(openfl.display.Tilemap);
		NpmProperties.expose(openfl.display.Tileset);
		NpmProperties.expose(openfl.events.FocusEvent);
		NpmProperties.expose(openfl.events.KeyboardEvent);
		NpmProperties.expose(openfl.events.MouseEvent);
		NpmProperties.expose(openfl.events.RenderEvent);
		NpmProperties.expose(openfl.text.TextField);
		NpmProperties.expose(openfl.text.TextFormat);
		return {
			Application: Application, Bitmap: Bitmap, BitmapData: BitmapData, DisplayObject: DisplayObject, Window: Window,
			DisplayObjectContainer: DisplayObjectContainer, DisplayObjectRenderer: DisplayObjectRenderer, DisplayObjectShader: DisplayObjectShader, CanvasRenderer: CanvasRenderer, DOMRenderer: DOMRenderer, Graphics: Graphics, InteractiveObject: InteractiveObject, Loader: Loader,
			LoaderInfo: LoaderInfo, MovieClip: MovieClip, OpenGLRenderer: OpenGLRenderer, Shader: Shader, Shape: Shape, SimpleButton: SimpleButton,
			Sprite: Sprite, Stage: Stage, Stage3D: Stage3D, Tile: Tile, TileContainer: TileContainer,
			Tilemap: Tilemap, Tileset: Tileset,
			BitmapDataChannel: {
				ALPHA: BitmapDataChannel.ALPHA,
				BLUE: BitmapDataChannel.BLUE,
				GREEN: BitmapDataChannel.GREEN,
				RED: BitmapDataChannel.RED
			},
			BlendMode: {
				ADD: BlendMode.ADD,
				ALPHA: BlendMode.ALPHA,
				DARKEN: BlendMode.DARKEN,
				DIFFERENCE: BlendMode.DIFFERENCE,
				ERASE: BlendMode.ERASE,
				HARDLIGHT: BlendMode.HARDLIGHT,
				INVERT: BlendMode.INVERT,
				LAYER: BlendMode.LAYER,
				LIGHTEN: BlendMode.LIGHTEN,
				MULTIPLY: BlendMode.MULTIPLY,
				NORMAL: BlendMode.NORMAL,
				OVERLAY: BlendMode.OVERLAY,
				SCREEN: BlendMode.SCREEN,
				SHADER: BlendMode.SHADER,
				SUBTRACT: BlendMode.SUBTRACT
			},
			ShaderParameterType: {
				BOOL: ShaderParameterType.BOOL,
				BOOL2: ShaderParameterType.BOOL2,
				BOOL3: ShaderParameterType.BOOL3,
				BOOL4: ShaderParameterType.BOOL4,
				FLOAT: ShaderParameterType.FLOAT,
				FLOAT2: ShaderParameterType.FLOAT2,
				FLOAT3: ShaderParameterType.FLOAT3,
				FLOAT4: ShaderParameterType.FLOAT4,
				INT: ShaderParameterType.INT,
				INT2: ShaderParameterType.INT2,
				INT3: ShaderParameterType.INT3,
				INT4: ShaderParameterType.INT4,
				MATRIX2X2: ShaderParameterType.MATRIX2X2,
				MATRIX2X3: ShaderParameterType.MATRIX2X3,
				MATRIX2X4: ShaderParameterType.MATRIX2X4,
				MATRIX3X2: ShaderParameterType.MATRIX3X2,
				MATRIX3X3: ShaderParameterType.MATRIX3X3,
				MATRIX3X4: ShaderParameterType.MATRIX3X4,
				MATRIX4X2: ShaderParameterType.MATRIX4X2,
				MATRIX4X3: ShaderParameterType.MATRIX4X3,
				MATRIX4X4: ShaderParameterType.MATRIX4X4
			},
			// Flash's abbreviations, which Stage.align stores, so stage.align === StageAlign.TOP_LEFT holds.
			// The published module used names ("topLeft") that its own Stage never returned.
			StageAlign: {
				BOTTOM: StageAlign.BOTTOM,
				BOTTOM_LEFT: StageAlign.BOTTOM_LEFT,
				BOTTOM_RIGHT: StageAlign.BOTTOM_RIGHT,
				LEFT: StageAlign.LEFT,
				RIGHT: StageAlign.RIGHT,
				TOP: StageAlign.TOP,
				TOP_LEFT: StageAlign.TOP_LEFT,
				TOP_RIGHT: StageAlign.TOP_RIGHT
			},
			StageScaleMode: {
				EXACT_FIT: StageScaleMode.EXACT_FIT,
				NO_BORDER: StageScaleMode.NO_BORDER,
				NO_SCALE: StageScaleMode.NO_SCALE,
				SHOW_ALL: StageScaleMode.SHOW_ALL
			}
		};
	}
	#end

	#end
}
#end
