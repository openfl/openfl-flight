package lime._internal.flight;

#if (js && (flight_esm || html5))
#if flight_esm
import flight.esm.HostWeb;
import flight.esm.types.sensors.Types.MotionReading;
#else
import flight.HostWeb;
import flight.Sensors;
import flight.Signals;
import flight.types.HasSystemSensors;
import flight.types.MotionReading;
import flight.types.Sensors as SensorSet;
#end

@:noCompletion
class BrowserAccelerometer
{
	private static final readings = new HostSignal<MotionReading>();
	private static var disconnectMotion:Void->Void;

	public static function subscribe(listener:Float->Float->Float->Void):Null<Void->Void>
	{
		#if flight_esm
		final host = HostWeb.webHostSensors;
		if (!host.isMotionSupported()) return null;
		#else
		final host:HasSystemSensors = cast HostWeb.webSystemHost;
		if (!Sensors.hasAccelerometer(host)) return null;
		#end
		final release = readings.subscribe(reading -> listener(reading.x, reading.y, reading.z));
		if (disconnectMotion == null)
		{
			try
			{
				#if flight_esm
				disconnectMotion = host.subscribeMotion((reading:MotionReading, _) -> readings.dispatch(reading));
				#else
				final sensors:SensorSet = Sensors.createSensors();
				Signals.connectSignal(sensors.onAccelerometer, readings.dispatch);
				Sensors.attachSensors(host, sensors);
				disconnectMotion = () -> Sensors.detachSensors(sensors);
				#end
			}
			catch (error:Dynamic)
			{
				release();
				throw error;
			}
		}
		return () -> {
			release();
			if (readings.isEmpty() && disconnectMotion != null)
			{
				final detach = disconnectMotion;
				disconnectMotion = null;
				detach();
			}
		};
	}
}
#end
