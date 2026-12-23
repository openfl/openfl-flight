package lime.media.openal._internal;

#if (lime >= "8.4.0-rc.1")
import haxe.io.Bytes;

/**
	ALC's capture, kept apart from Flight's playback devices. ALC's shared calls (`getString`, `getIntegerv`,
	`getError`, `isExtensionPresent`) reach capture only through these interfaces, and only ALC's capture calls name
	the implementation (`NativeCapture`, over OpenAL Soft). An application that never captures then keeps no
	reference to OpenAL Soft after dead code is removed, and does not load or link it.
**/
@:noCompletion
interface CaptureBackend
{
	/** alcGetString with no device: every name for the device specifiers, otherwise the one string; null for none **/
	function strings(param:Int):Array<String>;

	/** Whether OpenAL itself has the ALC extension `name` **/
	function isExtensionPresent(name:String):Bool;

	/** Opens a capture device, the default one when `name` is null; null when it cannot be opened **/
	function open(name:String, frequency:Int, format:Int, bufferSize:Int):CaptureDevice;
}

@:noCompletion
interface CaptureDevice
{
	function close():Bool;
	function start():Void;
	function stop():Void;
	function samples(buffer:Bytes, samples:Int):Void;
	function getInteger(param:Int):Int;
	function getError():Int;
	function getString(param:Int):String;
	function isExtensionPresent(name:String):Bool;
}
#end
