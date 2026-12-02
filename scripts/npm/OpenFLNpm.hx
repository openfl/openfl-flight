import openfl.events.Event;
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
import openfl.net.ObjectEncoding;
import openfl.utils.AssetManifest;
import openfl.utils.ByteArray.ByteArrayData;
import openfl.utils.CompressionAlgorithm;
import openfl.utils.Endian;
import openfl.utils.Timer;
import openfl.Vector.VectorData;

class OpenFLNpm {
	public static var api(default, null):Dynamic;

	public static function main():Void {
		#if npm_geom
		api = {Matrix: Matrix, Matrix3D: Matrix3D, Point: Point, Rectangle: Rectangle, Utils3D: Utils3D, Vector3D: Vector3D};
		#elseif npm_byte_array
		api = {ByteArray: ByteArrayData};
		#else
		api = {
			Vector: VectorData,
			geom: {Matrix: Matrix, Matrix3D: Matrix3D, Point: Point, Rectangle: Rectangle, Utils3D: Utils3D, Vector3D: Vector3D},
			events: {
				ErrorEvent: ErrorEvent,
				Event: Event,
				EventDispatcher: EventDispatcher,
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
}
