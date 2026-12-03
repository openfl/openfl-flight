import openfl.events.Event;
#if (!npm_geometry_2d && !npm_esm_core && !npm_esm_font && !npm_esm_media)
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
#if (!npm_geometry_2d && !npm_esm_core && !npm_esm_font && !npm_esm_input)
import openfl.media.ID3Info;
import openfl.media.Sound;
import openfl.media.SoundChannel;
import openfl.media.SoundLoaderContext;
import openfl.media.SoundMixer;
import openfl.media.SoundTransform;
#end
import openfl.net.ObjectEncoding;
import openfl.text.Font;
import openfl.text.FontStyle;
import openfl.text.FontType;
#if (!npm_geometry_2d && !npm_esm_core && !npm_esm_font && !npm_esm_media)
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
			#end
			#if !npm_esm_core
			ui: inputExports(),
			#end
			utils: {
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
	private static function fontExports():Dynamic {
		return {
				Font: Font,
				FontStyle: {BOLD: FontStyle.BOLD, BOLD_ITALIC: FontStyle.BOLD_ITALIC, ITALIC: FontStyle.ITALIC, REGULAR: FontStyle.REGULAR},
				FontType: {DEVICE: FontType.DEVICE, EMBEDDED: FontType.EMBEDDED, EMBEDDED_CFF: FontType.EMBEDDED_CFF}
			};
	}

	#if (!npm_geometry_2d && !npm_esm_core && !npm_esm_font && !npm_esm_media)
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
	#if (!npm_geometry_2d && !npm_esm_core && !npm_esm_font && !npm_esm_input)
	private static function mediaExports():Dynamic {
		return {ID3Info: ID3Info, Sound: Sound, SoundChannel: SoundChannel, SoundLoaderContext: SoundLoaderContext,
			SoundMixer: SoundMixer, SoundTransform: SoundTransform};
	}
	#end

}
