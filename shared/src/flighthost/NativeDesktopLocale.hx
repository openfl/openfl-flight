package flighthost;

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
		return readString(buffer -> LocaleAbi.read(pointer(buffer), buffer.length));

	#if openfl_flight_desktop_user_folders
	public static function getUserFolder(kind:Null<String>):Null<String>
	{
		final folder = switch (kind)
		{
			case null: 0;
			case "Desktop": 1;
			case "Documents": 2;
			default: return null;
		}
		return readString(buffer -> LocaleAbi.readUserFolder(folder, pointer(buffer), buffer.length));
	}
	#end

	private static function readString(read:Bytes->Int):Null<String>
	{
		var buffer = Bytes.alloc(64);
		while (true)
		{
			final length = read(buffer);
			if (length <= 0) return null;
			if (length <= buffer.length) return buffer.getString(0, length);
			buffer = Bytes.alloc(length);
		}
	}

	private static inline function pointer(buffer:Bytes):LocaleOutput
		return #if hl buffer.getData().bytes #else cpp.Pointer.arrayElem(buffer.getData(), 0).ptr #end;
}

#if cpp
@:include("openfl_desktop_locale.h")
#end
private extern class LocaleAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_locale_read") #else @:native("openfl_read_desktop_locale") #end
	static function read(output:LocaleOutput, capacity:Int):Int;
	#if openfl_flight_desktop_user_folders
	#if hl @:hlNative("flight", "openfl_desktop_user_folder_read") #else @:native("openfl_read_desktop_user_folder") #end
	static function readUserFolder(folder:Int, output:LocaleOutput, capacity:Int):Int;
	#end
}
#end
