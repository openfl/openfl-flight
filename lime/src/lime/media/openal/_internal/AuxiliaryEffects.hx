package lime.media.openal._internal;

#if openfl_flight_desktop_audio_aux_echo
import lime._internal.flight.FlightDesktopAudioAuxiliarySlot;
import lime.media.openal.AL;
import lime.system.CFFIPointer.ManagedHandle;

@:noCompletion
class Effect extends ManagedHandle
{
	public final owner:ManagedHandle;
	public var echo(default, null):Array<Float>;

	public function new(owner:ManagedHandle)
	{
		super();
		this.owner = owner;
	}

	public function setType(type:Int):Void
	{
		echo = type == AL.EFFECT_ECHO ? [0.1, 0.1, 0.5, 0.5, -1] : null;
	}

	public function setParameter(param:Int, value:Float):Int
	{
		if (echo == null || param < AL.ECHO_DELAY || param > AL.ECHO_SPREAD) return AL.INVALID_ENUM;
		final minimum = param == AL.ECHO_SPREAD ? -1 : 0;
		final maximum = switch (param)
		{
			case AL.ECHO_DELAY: 0.207;
			case AL.ECHO_LRDELAY: 0.404;
			case AL.ECHO_DAMPING: 0.99;
			default: 1.0;
		}
		if (!Math.isFinite(value) || value < minimum || value > maximum) return AL.INVALID_VALUE;
		echo[param - AL.ECHO_DELAY] = value;
		return AL.NO_ERROR;
	}
}

@:noCompletion
class AuxiliarySlot extends ManagedHandle
{
	public final name:Int;
	public final nativeSlot:FlightDesktopAudioAuxiliarySlot;
	#if openfl_flight_desktop_audio_filtered_sends
	public var automatic(default, null) = true;
	#end
	private final listener:Listener;
	private var echo:Array<Float>;
	private var gain:Float = 1;

	public function new(name:Int, nativeSlot:FlightDesktopAudioAuxiliarySlot, listener:Listener)
	{
		super();
		this.name = name;
		this.nativeSlot = nativeSlot;
		this.listener = listener;
	}

	public function setEffect(effect:Effect):Void
	{
		echo = effect?.echo?.copy();
		update();
	}

	public function setGain(value:Float):Void
	{
		gain = value;
		update();
	}

	#if openfl_flight_desktop_audio_filtered_sends
	public function setAutomatic(value:Bool):Void
	{
		if (automatic == value) return;
		automatic = value;
		listener.updateSpatial();
	}
	#end

	public function update():Void
	{
		if (listener.suspended) return;
		if (echo == null) nativeSlot.configureEcho(false, gain, 0, 0, 0, 0, 0);
		else nativeSlot.configureEcho(true, gain, echo[0], echo[1], echo[2], echo[3], echo[4]);
	}
}
#end
