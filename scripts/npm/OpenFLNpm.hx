
#if (npm_esm_display || (!npm_geometry_2d && !npm_esm_core && !npm_esm_font && !npm_esm_input && !npm_esm_media))
import openfl.Lib;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.DisplayObject;
import openfl.display.DisplayObjectContainer;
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
import openfl.text.TextField;
import openfl.text.TextFormat;
#end
import openfl.events.Event;
#if (!npm_geometry_2d && !npm_esm_core && !npm_esm_font && !npm_esm_media && !npm_esm_display)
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
#if (!npm_geometry_2d && !npm_esm_core && !npm_esm_font && !npm_esm_input && !npm_esm_display)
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
#if (!npm_geometry_2d && !npm_esm_core && !npm_esm_font && !npm_esm_media && !npm_esm_display)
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

class OpenFLNpm {
	public static var api(default, null):Dynamic;

	public static function main():Void {
		#if npm_geometry_2d
		api = {geom: {Matrix: Matrix, Point: Point, Rectangle: Rectangle}};
		#elseif npm_esm_font
		api = {text: fontExports()};
		#elseif npm_esm_input
		api = {events: {GameInputEvent: GameInputEvent}, ui: inputExports()};
		#elseif npm_esm_media
		api = {media: mediaExports()};
		#elseif npm_esm_display
		api = {
			display: displayExports(),
			display3D: display3DExports(),
			events: {FocusEvent: FocusEvent, KeyboardEvent: KeyboardEvent, MouseEvent: MouseEvent, RenderEvent: RenderEvent},
			text: {TextField: TextField, TextFormat: TextFormat},
			utils: {getTimer: Lib.getTimer}
		};
		#else
		api = {
			Vector: VectorData,
			#if npm_esm_core
			geom: {Matrix3D: Matrix3D, Utils3D: Utils3D, Vector3D: Vector3D},
			#else
			geom: {Matrix: Matrix, Matrix3D: Matrix3D, Point: Point, Rectangle: Rectangle, Utils3D: Utils3D, Vector3D: Vector3D},
			#end
			events: {
				ErrorEvent: ErrorEvent,
				Event: Event,
				EventDispatcher: EventDispatcher,
				#if !npm_esm_core
				GameInputEvent: GameInputEvent,
				FocusEvent: FocusEvent,
				KeyboardEvent: KeyboardEvent,
				MouseEvent: MouseEvent,
				RenderEvent: RenderEvent,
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
			#end
			#if !npm_esm_core
			ui: inputExports(),
			#end
			utils: {
				#if !npm_esm_core
				getTimer: Lib.getTimer,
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
		#end
	}
	#if (!npm_geometry_2d && !npm_esm_core && !npm_esm_input && !npm_esm_media && !npm_esm_display)
	private static function fontExports():Dynamic {
		return {
				Font: Font,
				#if !npm_esm_font
				TextField: TextField, TextFormat: TextFormat,
				#end
				FontStyle: {BOLD: FontStyle.BOLD, BOLD_ITALIC: FontStyle.BOLD_ITALIC, ITALIC: FontStyle.ITALIC, REGULAR: FontStyle.REGULAR},
				FontType: {DEVICE: FontType.DEVICE, EMBEDDED: FontType.EMBEDDED, EMBEDDED_CFF: FontType.EMBEDDED_CFF}
			};
	}

	#end

	#if (!npm_geometry_2d && !npm_esm_core && !npm_esm_font && !npm_esm_media && !npm_esm_display)
	private static function inputExports():Dynamic {
		return {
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
	#if (!npm_geometry_2d && !npm_esm_core && !npm_esm_font && !npm_esm_input && !npm_esm_display)
	private static function mediaExports():Dynamic {
		return {ID3Info: ID3Info, Sound: Sound, SoundChannel: SoundChannel, SoundLoaderContext: SoundLoaderContext,
			SoundMixer: SoundMixer, SoundTransform: SoundTransform};
	}
	#end

	#if (npm_esm_display || (!npm_geometry_2d && !npm_esm_core && !npm_esm_font && !npm_esm_input && !npm_esm_media))
	private static function display3DExports():Dynamic {
		NpmProperties.expose(openfl.display3D.Context3D);
		return {Context3D: Context3D, IndexBuffer3D: IndexBuffer3D, Program3D: Program3D, VertexBuffer3D: VertexBuffer3D};
	}

	private static function displayExports():Dynamic {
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
			Bitmap: Bitmap, BitmapData: BitmapData, DisplayObject: DisplayObject,
			DisplayObjectContainer: DisplayObjectContainer, Graphics: Graphics, InteractiveObject: InteractiveObject, Loader: Loader,
			LoaderInfo: LoaderInfo, Shader: Shader, Shape: Shape, SimpleButton: SimpleButton,
			Sprite: Sprite, Stage: Stage, Stage3D: Stage3D, Tile: Tile, TileContainer: TileContainer,
			Tilemap: Tilemap, Tileset: Tileset
		};
	}
	#end

}
