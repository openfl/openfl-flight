package openfl.media;

#if !flash
import openfl.events.EventDispatcher;

/** Camera discovery on a runtime without a video capture provider. **/
class Camera extends EventDispatcher
{
	public static var isSupported(default, null):Bool = false;

	/** Returns null when no camera is available. **/
	public static function getCamera(name:String = null):Camera
	{
		return null;
	}

	private function new()
	{
		super();
	}
}
#else
typedef Camera = flash.media.Camera;
#end
