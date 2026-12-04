package flighthost;

#if openfl_flight_desktop_text
import haxe.io.Bytes;
import flight.SdlServiceHost;

#if hl
private typedef BytePointer = hl.Bytes;
#else
private typedef BytePointer = cpp.Star<cpp.UInt8>;
#end
#elseif (js && flight_esm)
import flight.esm.HostWeb;
import js.Browser;
import js.html.ClipboardEvent;
#end

/** One plain-text clipboard source for both facades. **/
@:noCompletion
class ClipboardText
{
	private static var changed:HostSignal<String>;
	private static var cached:String;

	public static function observe(listener:String->Void):Void->Void
	{
		if (changed == null) changed = new HostSignal<String>();
		return changed.subscribe(listener);
	}

	#if openfl_flight_desktop_text
	private static var services:SdlServiceHost;

	public static function attachDesktop(host:SdlServiceHost):Void services = host;

	public static function detachDesktop(host:SdlServiceHost):Void
	{
		if (services == host) services = null;
	}

	private static inline function pointer(bytes:Bytes):BytePointer
		return #if hl bytes.getData().bytes #else cpp.Pointer.arrayElem(bytes.getData(), 0).ptr #end;
	#elseif (js && flight_esm)
	private static var listening = false;

	private static function attachBrowser():Void
	{
		if (listening || js.Syntax.code("typeof document === 'undefined'")) return;
		listening = true;
		Browser.document.addEventListener("paste", function(event:ClipboardEvent):Void {
			if (!event.isTrusted) return;
			final text = event.clipboardData == null ? "" : event.clipboardData.getData("text/plain");
			record(text == "" ? null : text);
		}, true);
	}
	#end

	public static function read():String
	{
		#if openfl_flight_desktop_text
		if (services != null && flight.HostSdlServices.pumpSdlServiceHost(services))
		{
			var bytes = Bytes.alloc(256);
			var length = DesktopClipboardAbi.read(services, pointer(bytes), bytes.length);
			while (length > bytes.length)
			{
				bytes = Bytes.alloc(length);
				length = DesktopClipboardAbi.read(services, pointer(bytes), bytes.length);
			}
			record(length > 0 ? bytes.getString(0, length) : null);
		}
		#elseif (js && flight_esm)
		attachBrowser();
		#end
		return cached;
	}

	public static function write(value:String):Bool
	{
		#if openfl_flight_desktop_text
		if (services != null)
		{
			final text = value == null ? "" : value;
			final bytes = Bytes.ofString(text);
			if (!DesktopClipboardAbi.write(services, pointer(bytes), bytes.length)) return false;
		}
		#elseif (js && flight_esm)
		attachBrowser();
		HostWeb.webHostClipboardText.writeText(value == null ? "" : value).catchError(_ -> false);
		#end
		record(value);
		return true;
	}

	private static function record(value:String):Void
	{
		if (cached == value) return;
		cached = value;
		if (changed != null) changed.dispatch(value);
	}
}

#if openfl_flight_desktop_text
#if cpp
@:include("openfl_desktop_text.h")
#end
private extern class DesktopClipboardAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_text_read_clipboard") #else @:native("openfl_desktop_text_read_clipboard") #end
	static function read(host:SdlServiceHost, bytes:BytePointer, capacity:Int):Int;

	#if hl @:hlNative("flight", "openfl_desktop_text_write_clipboard") #else @:native("openfl_desktop_text_write_clipboard") #end
	static function write(host:SdlServiceHost, bytes:BytePointer, length:Int):Bool;
}
#end
