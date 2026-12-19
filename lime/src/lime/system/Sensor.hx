package lime.system;

import lime.app.Event;

#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:allow(lime.app.Application)
class Sensor
{
	private static final sensors:Array<Sensor> = [];
	#if (lime >= "8.4.0-rc.1")
	private static var sensorByID = new Map<Int, Sensor>();

	/**
		Whether the sensor reports updates through `onUpdate`. A sensor that
		reports uses power, and its updates wake an application that waits
		for input, so only the accelerometer starts enabled.
	**/
	public var enabled(get, set):Bool;
	#end

	public var id:Int;
	public var onUpdate = new Event<Float->Float->Float->Void>();
	public var type:SensorType;
	#if (lime >= "8.4.0-rc.1")
	@:noCompletion private var __enabled:Bool;
	#end

	private function new(type:SensorType, id:Int)
	{
		this.type = type;
		this.id = id;
		#if (lime >= "8.4.0-rc.1")
		__enabled = (type == SensorType.ACCELEROMETER);
		#end
	}

	public static function getSensors(type:SensorType = null):Array<Sensor>
	{
		return type == null ? sensors.copy() : sensors.filter(sensor -> sensor.type == type);
	}

	private static function registerSensor(type:SensorType, id:Int):Sensor
	{
		final sensor = new Sensor(type, id);
		sensors.push(sensor);
		#if (lime >= "8.4.0-rc.1")
		sensorByID.set(id, sensor);
		#end
		return sensor;
	}

	#if (lime >= "8.4.0-rc.1")
	@:noCompletion private function get_enabled():Bool
	{
		return __enabled;
	}

	@:noCompletion private function set_enabled(value:Bool):Bool
	{
		// The only sensor lime-flight reads is the browser's accelerometer, whose updates stop while it is disabled
		__enabled = value;
		return __enabled;
	}
	#end
}
