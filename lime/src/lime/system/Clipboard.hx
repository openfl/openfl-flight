package lime.system;

import flighthost.ClipboardText;
import lime.app.Event;

/** Reads and writes text on the system clipboard. **/
class Clipboard
{
	public static var onUpdate = new Event<Void->Void>();
	public static var text(get, set):String;
	#if (js && html5)
	@:noCompletion private static var _text(get, never):String;

	private static inline function get__text():String return ClipboardText.read();
	#end

	private static function __init__():Void
	{
		ClipboardText.observe(_ -> onUpdate.dispatch());
	}

	private static inline function get_text():String return ClipboardText.read();

	private static function set_text(value:String):String
	{
		ClipboardText.write(value);
		return value;
	}
}
