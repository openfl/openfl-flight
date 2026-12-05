package lime.media.openal._internal;

#if openfl_flight_desktop_audio_direct_filter
import lime.media.openal.AL;
import lime.system.CFFIPointer.ManagedHandle;

/** Device-owned filter parameters copied when a source attaches the filter. **/
@:noCompletion
class Filter extends ManagedHandle
{
	public final owner:ManagedHandle;
	public var type(default, null) = AL.FILTER_NULL;
	public var gain:Float = 1;
	public var gainLF:Float = 1;
	public var gainHF:Float = 1;

	public function new(owner:ManagedHandle)
	{
		super();
		this.owner = owner;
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
