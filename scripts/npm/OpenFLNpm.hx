import openfl.events.Event;
import openfl.events.EventDispatcher;
import openfl.events.TimerEvent;
import openfl.geom.Matrix;
import openfl.geom.Point;
import openfl.geom.Rectangle;
import openfl.geom.Vector3D;
import openfl.utils.Timer;

class OpenFLNpm {
	public static var api(default, null):Dynamic;

	public static function main():Void {
		api = {
			geom: {Matrix: Matrix, Point: Point, Rectangle: Rectangle, Vector3D: Vector3D},
			events: {Event: Event, EventDispatcher: EventDispatcher, TimerEvent: TimerEvent},
			utils: {Timer: Timer}
		};
	}
}
