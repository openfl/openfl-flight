package lime._internal.flight;

#if openfl_flight_desktop_audio_aux_echo
import flight.SdlServiceHost;

@:noCompletion
class FlightDesktopAudioAuxiliarySlot
{
	private var host:SdlServiceHost;
	public var handle(default, null):Int;

	private function new() {}

	public static function open(host:SdlServiceHost, device:Int):FlightDesktopAudioAuxiliarySlot
	{
		final handle = AuxiliarySlotAbi.open(host, device);
		if (handle == 0) return null;
		final slot = new FlightDesktopAudioAuxiliarySlot();
		slot.host = host;
		slot.handle = handle;
		return slot;
	}

	public function configureEcho(enabled:Bool, gain:Float, delay:Float, lrDelay:Float, damping:Float, feedback:Float, spread:Float):Void
	{
		AuxiliarySlotAbi.configureEcho(host, handle, enabled, gain, delay, lrDelay, damping, feedback, spread);
	}

	public function close():Void
	{
		if (handle == 0) return;
		AuxiliarySlotAbi.close(host, handle);
		handle = 0;
	}
}

#if cpp
@:include("openfl_desktop_audio_samples.h")
#end
private extern class AuxiliarySlotAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_audio_aux_open") #else @:native("openfl_desktop_audio_aux_open") #end
	static function open(host:SdlServiceHost, device:Int):Int;

	#if hl @:hlNative("flight", "openfl_desktop_audio_aux_configure_echo") #else @:native("openfl_desktop_audio_aux_configure_echo") #end
	static function configureEcho(host:SdlServiceHost, slot:Int, enabled:Bool, gain:Single, delay:Single, lrDelay:Single, damping:Single, feedback:Single,
		spread:Single):Void;

	#if hl @:hlNative("flight", "openfl_desktop_audio_aux_close") #else @:native("openfl_desktop_audio_aux_close") #end
	static function close(host:SdlServiceHost, slot:Int):Void;
}
#end
