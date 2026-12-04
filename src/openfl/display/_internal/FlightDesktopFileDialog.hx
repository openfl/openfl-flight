package openfl.display._internal;

#if openfl_flight_desktop_dialog
import haxe.io.Bytes;
import openfl.net.FileFilter;

enum abstract FlightDesktopFileDialogMode(Int)
{
	var OPEN = 1;
	var SAVE = 2;
	var FOLDER = 3;
}

#if hl
private typedef NativeDialogHandle = hl.Bytes;
private typedef NativeServiceHandle = hl.Bytes;
private typedef BytePointer = hl.Bytes;
#else
@:include("openfl_desktop_dialog.h")
@:native("OpenflDesktopDialog")
@:unreflective
private extern class DesktopFileDialogHandle {}

private typedef NativeDialogHandle = cpp.Star<DesktopFileDialogHandle>;
private typedef NativeServiceHandle = cpp.ConstStar<cpp.Void>;
private typedef BytePointer = cpp.Star<cpp.UInt8>;
#end

@:access(openfl.display._internal.FlightDesktopHost)
@:allow(openfl.display._internal.FlightDesktopHost)
@:noCompletion
class FlightDesktopFileDialog
{
	private var native:NativeDialogHandle;
	private var completed:(Array<String>, String)->Void;
	private var buffer = Bytes.alloc(512);

	public static function show(mode:FlightDesktopFileDialogMode, multiple:Bool, defaultName:String, filters:Array<FileFilter>,
			completed:(Array<String>, String)->Void, title:String = null, startPath:String = null):Bool
	{
		final desktop = FlightDesktopHost.current;
		if (desktop == null) return false;
		var options = "";
		switch (mode)
		{
			case SAVE: options = defaultName ?? "";
			case OPEN:
				if (filters != null)
				{
					final entries = [];
					for (filter in filters)
					{
						if (filter == null) continue;
						final patterns = [];
						for (pattern in (filter.extension ?? "*").split(";"))
						{
							pattern = StringTools.trim(pattern);
							if (pattern == "*.*") pattern = "*";
							else if (StringTools.startsWith(pattern, "*.")) pattern = pattern.substr(2);
							if (pattern != "") patterns.push(pattern);
						}
						entries.push(filter.description ?? "");
						entries.push(patterns.length == 0 ? "*" : patterns.join(";"));
					}
					options = entries.join("\x00");
				}
			case FOLDER:
		}
		var operation:Int = cast mode;
		if (title != null || startPath != null)
		{
			// Configured operations share the base modes with two extra fields.
			operation += 3;
			options = (title ?? "") + "\x00" + (startPath ?? "") + "\x00" + options;
		}
		final bytes = Bytes.ofString(options + "\x00");
		final input:BytePointer = #if hl bytes.getData() #else cpp.Pointer.arrayElem(bytes.getData(), 0).ptr #end;
		final handle = DialogAbi.open(cast desktop.services, operation, multiple, input, bytes.length - 1);
		if (handle == null) return false;
		final dialog = new FlightDesktopFileDialog();
		dialog.native = handle;
		dialog.completed = completed;
		desktop.dialogs.push(dialog);
		return true;
	}

	private function new() {}

	private function poll():Bool
	{
		if (native == null) return true;
		var length = DialogAbi.poll(native, destination(), buffer.length);
		if (length == 0) return false;
		if (length > buffer.length)
		{
			buffer = Bytes.alloc(length);
			length = DialogAbi.poll(native, destination(), buffer.length);
		}
		final status = buffer.get(0);
		close();
		switch (status)
		{
			case 0: completed([], null);
			case 1:
				// Decode each path independently because HashLink stops UTF-8 decoding at NUL.
				final paths = [];
				var start = 1;
				for (index in 1...length)
				{
					if (buffer.get(index) == 0)
					{
						paths.push(buffer.getString(start, index - start));
						start = index + 1;
					}
				}
				paths.push(buffer.getString(start, length - start));
				completed(paths, null);
			case 2: completed([], buffer.getString(1, length - 1));
			default: completed([], "The native dialog returned an unexpected status.");
		}
		return true;
	}

	private inline function destination():BytePointer
	{
		return #if hl buffer.getData() #else cpp.Pointer.arrayElem(buffer.getData(), 0).ptr #end;
	}

	private function close():Void
	{
		if (native == null) return;
		DialogAbi.close(native);
		native = null;
	}
}

#if cpp
@:include("openfl_desktop_dialog.h")
#end
private extern class DialogAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_dialog_open") #else @:native("openfl_open_desktop_dialog") #end
	static function open(host:NativeServiceHandle, operation:Int, multiple:Bool, options:BytePointer, length:Int):NativeDialogHandle;

	#if hl @:hlNative("flight", "openfl_desktop_dialog_poll") #else @:native("openfl_poll_desktop_dialog") #end
	static function poll(dialog:NativeDialogHandle, buffer:BytePointer, capacity:Int):Int;

	#if hl @:hlNative("flight", "openfl_desktop_dialog_close") #else @:native("openfl_close_desktop_dialog") #end
	static function close(dialog:NativeDialogHandle):Void;
}
#end
