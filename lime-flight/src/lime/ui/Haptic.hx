package lime.ui;

#if (js && html5 && flight_esm)
import flight.esm.Haptics;
import flight.esm.HostWeb;
#elseif (js && html5)
import js.Browser;
#end

#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
class Haptic
{
	public static function vibrate(period:Int, duration:Int):Void
	{
		#if (js && html5)
		final pattern:Array<Int> = if (period == 0)
		{
			[duration];
		}
		else
		{
			final interval = Math.ceil(period / 2);
			final count = Math.ceil((duration / period) * 2);
			// The first slot is a pause so the browser starts with the same timing as Lime.
			final waveform = [0];
			for (_ in 0...count) waveform.push(interval);
			waveform;
		};
		#if flight_esm
		Haptics.vibrateDevicePattern(HostWeb.webHostHaptics, [for (milliseconds in pattern) (milliseconds : Float)]);
		#else
		try Browser.navigator.vibrate(pattern) catch (_:Dynamic) {}
		#end
		#end
	}
}
