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
import openfl.utils.Timer;
import openfl.Vector.VectorData;

class OpenFLNpm {
	public static var api(default, null):Dynamic;

	public static function main():Void {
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
			utils: {Timer: Timer}
		};
	}
}
