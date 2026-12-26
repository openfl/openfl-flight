package lime._internal.flight;

#if openfl_flight_desktop_dialog
import haxe.io.Bytes;
import flight.SdlServiceHost;

enum abstract DesktopFileDialogMode(Int)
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

typedef DesktopFileDialogFilter =
{
	var description:String;
	var extension:String;
}

@:noCompletion
@:unreflective
class DesktopFileDialog
{
	private var native:NativeDialogHandle;
	private final completed:(Array<String>, String)->Void;
	private var buffer = Bytes.alloc(512);

	public static function open(host:SdlServiceHost, mode:DesktopFileDialogMode, multiple:Bool, defaultName:String,
		filters:Array<DesktopFileDialogFilter>, completed:(Array<String>, String)->Void, ?title:String, ?startPath:String):DesktopFileDialog
	{
		final filterOptions = mode == FOLDER ? "" : encodeFilters(filters);
		var options = switch (mode)
		{
			case OPEN: filterOptions;
			case SAVE:
				final name = defaultName ?? "";
				filterOptions == "" ? name : name + "\x00" + filterOptions;
			case FOLDER: "";
		};
		var operation:Int = cast mode;
		if (title != null || startPath != null || (mode == SAVE && filterOptions != ""))
		{
			// Configured operations share the base modes with two extra fields.
			operation += 3;
			options = (title ?? "") + "\x00" + (startPath ?? "") + "\x00" + options;
		}
		final bytes = Bytes.ofString(options + "\x00");
		final input:BytePointer = #if hl bytes.getData() #else cpp.Pointer.arrayElem(bytes.getData(), 0).ptr #end;
		final handle = DialogAbi.open(cast host, operation, multiple, input, bytes.length - 1);
		if (handle == null) return null;
		final dialog = new DesktopFileDialog(completed);
		dialog.native = handle;
		return dialog;
	}

	private static function encodeFilters(filters:Array<DesktopFileDialogFilter>):String
	{
		if (filters == null) return "";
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
		return entries.join("\x00");
	}

	private function new(completed:(Array<String>, String)->Void)
	{
		this.completed = completed;
	}

	public function poll():Bool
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

	public function close():Void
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
