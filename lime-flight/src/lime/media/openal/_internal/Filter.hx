package lime.media.openal._internal;

#if openfl_flight_desktop_audio_direct_filter
import lime.media.openal.AL;
import lime.system.CFFIPointer.ManagedHandle;

/** Device-owned filter parameters copied when a source attaches the filter. **/
@:noCompletion
class Filter extends ManagedHandle
{
	// The hxcpp allocator assigns these fields even in device-only builds.
	@:keep public final owner:ManagedHandle;
	@:keep public final name:Int;
	public var type(default, null) = AL.FILTER_NULL;
	public var gain:Float = 1;
	public var gainLF:Float = 1;
	public var gainHF:Float = 1;

	public function new(owner:ManagedHandle, name:Int = 0)
	{
		super();
		this.owner = owner;
		this.name = name;
	}

	public function setType(value:Int):Void
	{
		type = value;
		gain = 1;
		gainLF = 1;
		gainHF = 1;
	}
}
#end
