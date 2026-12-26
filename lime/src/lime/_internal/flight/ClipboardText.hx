package lime._internal.flight;

#if openfl_flight_desktop_text
import haxe.io.Bytes;
import flight.SdlServiceHost;

#if hl
private typedef BytePointer = hl.Bytes;
#else
private typedef BytePointer = cpp.Star<cpp.UInt8>;
#end
#if openfl_flight_desktop_clipboard_watch
#if hl
private typedef ClipboardWatch = hl.Bytes;
#else
@:include("openfl_desktop_text.h")
@:native("DesktopClipboardWatch")
@:unreflective
private extern class NativeClipboardWatch {}
private typedef ClipboardWatch = cpp.Star<NativeClipboardWatch>;
#end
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
	#if openfl_flight_desktop_clipboard_watch
	private static var watch:ClipboardWatch;
	#end

	public static function attachDesktop(host:SdlServiceHost):Void
	{
		if (services == host) return;
		if (services != null) detachDesktop(services);
		services = host;
		#if openfl_flight_desktop_clipboard_watch
		watch = DesktopClipboardAbi.watch(host);
		#end
	}

	public static function detachDesktop(host:SdlServiceHost):Void
	{
		if (services != host) return;
		#if openfl_flight_desktop_clipboard_watch
		if (watch != null) DesktopClipboardAbi.freeWatch(watch);
		watch = null;
		#end
		services = null;
	}

	#if openfl_flight_desktop_clipboard_watch
	public static function pumpDesktop():Void
	{
		if (watch != null && DesktopClipboardAbi.takeWatch(watch)) read();
	}
	#end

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
		// Desktop clipboards hold C strings, as Lime's SDL clipboard does: the text ends at its first NUL.
		final terminator = value == null ? -1 : value.indexOf("\x00");
		if (terminator >= 0) value = value.substr(0, terminator);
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

	#if openfl_flight_desktop_clipboard_formats
	/** Whether the desktop clipboard takes data by MIME type, as where the desktop text host is attached **/
	public static function hasFormats():Bool
		return services != null;

	/**
		Replaces what the clipboard holds with `items`, each data under its MIME type, or empties it for none.
		The text, if any, is among them under the text types.
	**/
	public static function setItems(items:Array<{mime:String, data:Bytes}>):Bool
	{
		final output = new haxe.io.BytesOutput();
		output.bigEndian = false;
		for (item in items)
		{
			final mime = Bytes.ofString(item.mime);
			output.writeInt32(mime.length);
			output.write(mime);
			output.writeInt32(item.data.length);
			output.write(item.data);
		}
		final encoded = output.getBytes();
		final set = DesktopClipboardAbi.setItems(encoded.length == 0 ? null : pointer(encoded), encoded.length);
		// What the clipboard's text is now
		read();
		return set;
	}

	/** The clipboard's data under `mime`, or null where it holds none **/
	public static function getData(mime:String):Bytes
	{
		final name = Bytes.ofString(mime);
		var bytes = Bytes.alloc(256);
		var length = DesktopClipboardAbi.getData(pointer(name), name.length, pointer(bytes), bytes.length);
		while (length > bytes.length)
		{
			bytes = Bytes.alloc(length);
			length = DesktopClipboardAbi.getData(pointer(name), name.length, pointer(bytes), bytes.length);
		}
		return length < 0 ? null : bytes.sub(0, length);
	}

	public static function hasData(mime:String):Bool
	{
		final name = Bytes.ofString(mime);
		return DesktopClipboardAbi.hasData(pointer(name), name.length);
	}
	#end

	#if js
	/** Keeps the text a paste held, without dispatching, where the paste is announced once with its other formats **/
	public static function rememberPasted(value:String):Void
	{
		cached = value;
	}
	#end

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

	#if openfl_flight_desktop_clipboard_watch
	#if hl @:hlNative("flight", "openfl_desktop_clipboard_watch") #else @:native("openfl_desktop_clipboard_watch") #end
	static function watch(host:SdlServiceHost):ClipboardWatch;

	#if hl @:hlNative("flight", "openfl_desktop_clipboard_watch_take") #else @:native("openfl_desktop_clipboard_watch_take") #end
	static function takeWatch(watch:ClipboardWatch):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_clipboard_watch_free") #else @:native("openfl_desktop_clipboard_watch_free") #end
	static function freeWatch(watch:ClipboardWatch):Void;
	#end

	#if openfl_flight_desktop_clipboard_formats
	#if hl @:hlNative("flight", "openfl_desktop_clipboard_set_items") #else @:native("openfl_desktop_clipboard_set_items") #end
	static function setItems(data:BytePointer, length:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_clipboard_get_data") #else @:native("openfl_desktop_clipboard_get_data") #end
	static function getData(mime:BytePointer, mimeLength:Int, destination:BytePointer, capacity:Int):Int;

	#if hl @:hlNative("flight", "openfl_desktop_clipboard_has_data") #else @:native("openfl_desktop_clipboard_has_data") #end
	static function hasData(mime:BytePointer, mimeLength:Int):Bool;
	#end
}
#end
