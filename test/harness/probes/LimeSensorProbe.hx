import lime.app.Application;
import lime.system.Sensor;
import lime.system.SensorType;
import openfl.events.AccelerometerEvent;
import openfl.sensors.Accelerometer;

#if (js && html5)
import js.Browser;
import js.html.DeviceMotionEvent;
#end

class LimeSensorProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		if (Sensor.getSensors().length != 0) throw "Sensors were registered before application startup.";
		final app = new Application();
		#if (js && html5)
		final sensors = Sensor.getSensors(SensorType.ACCELEROMETER);
		if (sensors.length != 1 || sensors[0].id != 0 || sensors[0].type != SensorType.ACCELEROMETER)
			throw "Incorrect browser sensor registration.";
		final sensor = sensors[0];
		sensors.resize(0);
		if (Sensor.getSensors()[0] != sensor) throw "The sensor registry exposed its own array.";

		js.Syntax.code("Object.defineProperty(window, 'Accelerometer', {value: function () {}, configurable: true})");
		#if flight_esm
		final registrations = {count: 0};
		final addListener = Browser.window.addEventListener;
		js.Syntax.code("window.addEventListener = function (type, callback, options) { if (type === 'devicemotion') {0}.count++; return {1}(type, callback, options); }",
			registrations, addListener);
		#end
		final observed:Array<Float> = [];
		sensor.onUpdate.add((x, y, z) -> {
			observed.push(x);
			observed.push(y);
			observed.push(z);
		});
		app.exec();
		if (!Accelerometer.isSupported) throw "OpenFL did not detect the browser motion source.";
		#if flight_esm
		js.Syntax.code("window.addEventListener = {0}", addListener);
		if (registrations.count != 1) throw "Lime and OpenFL did not share a single browser motion subscription.";
		#end
		Browser.window.dispatchEvent(new DeviceMotionEvent("devicemotion", {
			accelerationIncludingGravity: {x: 3, y: -2, z: 1.5}
		}));
		if (observed.length != 3 || observed[0] != 3 || observed[1] != -2 || observed[2] != 1.5)
			throw "Lime did not forward one motion reading with the expected acceleration.";

		var openflReading:AccelerometerEvent = null;
		final accelerometer = new Accelerometer();
		accelerometer.addEventListener(AccelerometerEvent.UPDATE, (event:AccelerometerEvent) -> openflReading = event);
		if (openflReading == null || openflReading.accelerationX != 3 || openflReading.accelerationY != -2 || openflReading.accelerationZ != 1.5)
			throw "OpenFL did not receive the shared acceleration reading.";
		#if FLX_ACCELEROMETER
		final flixel = new flixel.input.FlxAccelerometer();
		if (!flixel.isSupported || flixel.x != 0.3 || flixel.y != -0.2 || flixel.z != 0.15)
			throw "HaxeFlixel did not receive acceleration in the expected units.";
		#end
		Browser.document.body.dataset.flightApp = "pass";
		#else
		if (Sensor.getSensors().length != 0 || Sensor.getSensors(SensorType.ACCELEROMETER).length != 0)
			throw "The desktop target reported an accelerometer.";
		if (Accelerometer.isSupported) throw "OpenFL reported an accelerometer on desktop.";
		var reading:AccelerometerEvent = null;
		new Accelerometer().addEventListener(AccelerometerEvent.UPDATE, (event:AccelerometerEvent) -> reading = event);
		if (reading == null || reading.accelerationX != 0 || reading.accelerationY != 1 || reading.accelerationZ != 0)
			throw "OpenFL did not deliver the default reading on an unsupported device.";
		Sys.println("PASS Lime desktop sensor registry and OpenFL default reading");
		#end
	}
}
