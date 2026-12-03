package openfl.system._internal;

#if openfl_flight_desktop_locale
import haxe.io.Bytes;

#if hl
private typedef LocaleOutput = hl.Bytes;
#else
private typedef LocaleOutput = cpp.Star<cpp.UInt8>;
#end

@:noCompletion
class NativeDesktopLocale
{
	public static function get():Null<String>
	{
		var buffer = Bytes.alloc(64);
		while (true)
		{
			final output:LocaleOutput = #if hl buffer.getData() #else cpp.Pointer.arrayElem(buffer.getData(), 0).ptr #end;
			final length = LocaleAbi.read(output, buffer.length);
			if (length <= 0) return null;
			if (length <= buffer.length) return buffer.getString(0, length);
			buffer = Bytes.alloc(length);
		}
	}
}

#if cpp
@:include("openfl_desktop_locale.h")
#end
private extern class LocaleAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_locale_read") #else @:native("openfl_read_desktop_locale") #end
	static function read(output:LocaleOutput, capacity:Int):Int;
}
#end
