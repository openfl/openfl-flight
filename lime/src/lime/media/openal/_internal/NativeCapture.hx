package lime.media.openal._internal;

#if (lime >= "8.4.0-rc.1" && lime_cffi && !macro)
import haxe.io.Bytes;
import lime.media.openal._internal.CaptureBackend;

/**
	ALC's capture over OpenAL Soft (lime._internal.flight.AudioCaptures). Nothing names it: ALC finds it by name, and
	lime._internal.macros.CaptureMacro adds it only to an application that captures.
**/
@:noCompletion
@:keep
class NativeCapture implements CaptureBackend
{
	public function new() {}

	public function strings(param:Int):Array<String>
	{
		return lime._internal.flight.AudioCaptures.getStrings(param);
	}

	public function isExtensionPresent(name:String):Bool
	{
		return lime._internal.flight.AudioCaptures.isExtensionPresent(null, name);
	}

	public function open(name:String, frequency:Int, format:Int, bufferSize:Int):CaptureDevice
	{
		final device = lime._internal.flight.AudioCaptures.open(name, frequency, format, bufferSize);
		return device == null ? null : new NativeCaptureDevice(device);
	}
}

@:noCompletion
private class NativeCaptureDevice implements CaptureDevice
{
	private final device:lime._internal.flight.AudioCaptures;

	public function new(device:lime._internal.flight.AudioCaptures)
	{
		this.device = device;
	}

	public function close():Bool
	{
		return device.close();
	}

	public function start():Void
	{
		device.start();
	}

	public function stop():Void
	{
		device.stop();
	}

	public function samples(buffer:Bytes, samples:Int):Void
	{
		device.samples(buffer, samples);
	}

	public function getInteger(param:Int):Int
	{
		return device.getInteger(param);
	}

	public function getError():Int
	{
		return device.getError();
	}

	public function getString(param:Int):String
	{
		return device.getString(param);
	}

	public function isExtensionPresent(name:String):Bool
	{
		return lime._internal.flight.AudioCaptures.isExtensionPresent(device, name);
	}
}
#end
