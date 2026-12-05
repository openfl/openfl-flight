package openfl.display._internal;

#if openfl_flight_desktop_window
import haxe.io.Bytes;

typedef FlightDesktopWindowBounds =
{
	final x:Int;
	final y:Int;
	final width:Int;
	final height:Int;
}

enum abstract FlightDesktopWindowCommand(Int) to Int
{
	var MOVE = 0;
	var FOCUS = 1;
	var FULLSCREEN = 2;
	var VISIBLE = 3;
	var MINIMIZE = 4;
	var MAXIMIZE = 5;
	var RESTORE = 6;
	var MINIMUM_SIZE = 7;
	var MAXIMUM_SIZE = 8;
	var RESIZABLE = 9;
	var CURSOR = 10;
	var WATCH_CLOSE_REQUESTS = 11;
	var TAKE_CLOSE_REQUEST = 12;
	var DECORATED = 13;
}

#if hl
private typedef GeometryHandle = hl.Bytes;
private typedef WindowHandle = hl.Bytes;
private typedef RecordPointer = hl.Bytes;
#else
@:include("openfl_desktop_window.h")
@:native("DesktopWindowGeometry")
@:unreflective
private extern class NativeGeometry {}

private typedef GeometryHandle = cpp.Star<NativeGeometry>;
private typedef WindowHandle = cpp.ConstStar<cpp.Void>;
private typedef RecordPointer = cpp.Star<cpp.UInt8>;
#end

/** Accesses the host's logical window geometry outside its native event pump. */
@:allow(openfl.display._internal.FlightDesktopHost)
@:noCompletion
class FlightDesktopWindowGeometry
{
	private final record = Bytes.alloc(16);
	private var geometry:GeometryHandle;

	private function new() {}

	public static function openURL(value:String):Bool
	{
		if (value == null || value == "") return false;
		final url = Bytes.ofString(value);
		final data:RecordPointer = #if hl url.getData() #else cpp.Pointer.arrayElem(url.getData(), 0).ptr #end;
		return DesktopWindowAbi.openURL(data, url.length);
	}

	private static function attach(sdl:flight.SdlGlHost, winit:flight.WinitHost):FlightDesktopWindowGeometry
	{
		var binding = new FlightDesktopWindowGeometry();
		var window:WindowHandle = winit == null ? cast sdl : cast winit;
		binding.geometry = DesktopWindowAbi.attach(window, winit != null);
		if (binding.geometry == null) throw new haxe.Exception("Flight could not provide desktop window geometry.");
		return binding;
	}

	private function getBounds():FlightDesktopWindowBounds
	{
		var destination:RecordPointer = #if hl record.getData() #else cpp.Pointer.arrayElem(record.getData(), 0).ptr #end;
		if (!DesktopWindowAbi.read(geometry, destination)) throw new haxe.Exception("Flight could not read the desktop window bounds.");
		return {x: record.getInt32(0), y: record.getInt32(4), width: record.getInt32(8), height: record.getInt32(12)};
	}

	private function resize(width:Int, height:Int):Void
	{
		if (!DesktopWindowAbi.resize(geometry, width, height)) throw new haxe.Exception("Flight could not resize the desktop window.");
	}

	private inline function isActive():Bool return DesktopWindowAbi.active(geometry);
	private inline function isFullscreen():Bool return DesktopWindowAbi.fullscreen(geometry);

	private function title(value:String):Bool
	{
		final text = Bytes.ofString(value == null ? "" : value);
		final data:RecordPointer = text.length == 0 ? null : #if hl text.getData() #else cpp.Pointer.arrayElem(text.getData(), 0).ptr #end;
		return DesktopWindowAbi.title(geometry, data, text.length);
	}

	private inline function command(operation:FlightDesktopWindowCommand, first:Int, second:Int):Bool
		return DesktopWindowAbi.command(geometry, operation, first, second);

	private function close():Void
	{
		DesktopWindowAbi.free(geometry);
		geometry = null;
	}
}

#if cpp
@:include("openfl_desktop_window.h")
#end
private extern class DesktopWindowAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_open_url") #else @:native("openfl_desktop_open_url") #end
	static function openURL(url:RecordPointer, length:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_window_geometry") #else @:native("openfl_desktop_window_geometry") #end
	static function attach(window:WindowHandle, winit:Bool):GeometryHandle;

	#if hl @:hlNative("flight", "openfl_desktop_window_read") #else @:native("openfl_desktop_window_read") #end
	static function read(geometry:GeometryHandle, destination:RecordPointer):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_window_resize") #else @:native("openfl_desktop_window_resize") #end
	static function resize(geometry:GeometryHandle, width:Int, height:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_window_active") #else @:native("openfl_desktop_window_active") #end
	static function active(geometry:GeometryHandle):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_window_fullscreen") #else @:native("openfl_desktop_window_fullscreen") #end
	static function fullscreen(geometry:GeometryHandle):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_window_title") #else @:native("openfl_desktop_window_title") #end
	static function title(geometry:GeometryHandle, title:RecordPointer, length:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_window_command") #else @:native("openfl_desktop_window_command") #end
	static function command(geometry:GeometryHandle, operation:Int, first:Int, second:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_window_geometry_free") #else @:native("openfl_desktop_window_geometry_free") #end
	static function free(geometry:GeometryHandle):Void;
}
#end
