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

	public var id:Int;
	public var onUpdate = new Event<Float->Float->Float->Void>();
	public var type:SensorType;

	private function new(type:SensorType, id:Int)
	{
		this.type = type;
		this.id = id;
	}

	public static function getSensors(type:SensorType = null):Array<Sensor>
	{
		return type == null ? sensors.copy() : sensors.filter(sensor -> sensor.type == type);
	}

	private static function registerSensor(type:SensorType, id:Int):Sensor
	{
		final sensor = new Sensor(type, id);
		sensors.push(sensor);
		return sensor;
	}
}
