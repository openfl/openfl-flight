package lime.ui;

import haxe.io.Bytes;
import haxe.io.Path;
import lime.app.Event;
import lime.utils.Resource;
#if (openfl_flight_native_host && openfl_flight_desktop_dialog && (hl || cpp))
import lime._internal.flight.DesktopFileDialog.DesktopFileDialogMode;
import lime._internal.flight.DesktopServices;
import sys.FileSystem;
import sys.io.File;
#elseif (js && html5)
import lime._internal.flight.WebFileDownload;
import lime.graphics.Image;
#end

/** Selects local files or saves file contents through the host. **/
#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(lime.graphics.Image)
class FileDialog
{
	public var onCancel = new Event<Void->Void>();
	public var onOpen = new Event<Resource->Void>();
	public var onSave = new Event<String->Void>();
	public var onSelect = new Event<String->Void>();
	public var onSelectMultiple = new Event<Array<String>->Void>();

	public function new() {}

	public function browse(type:FileDialogType = null, filter:String = null, defaultPath:String = null, title:String = null):Bool
	{
		#if (openfl_flight_native_host && openfl_flight_desktop_dialog && (hl || cpp))
		type = type ?? FileDialogType.OPEN;
		return show(type, filter, defaultPath, title, paths -> {
			if (type == OPEN_MULTIPLE) onSelectMultiple.dispatch(paths);
			else
			{
				var path = paths[0];
				if (type == SAVE && filter != null && path.indexOf(".") == -1) path += "." + filter;
				onSelect.dispatch(path);
			}
		});
		#else
		return cancel();
		#end
	}

	public function open(filter:String = null, defaultPath:String = null, title:String = null):Bool
	{
		#if (openfl_flight_native_host && openfl_flight_desktop_dialog && (hl || cpp))
		return show(OPEN, filter, defaultPath, title, paths -> {
			var data:Bytes;
			try data = File.getBytes(paths[0]) catch (_:Dynamic)
			{
				cancel();
				return;
			}
			onOpen.dispatch(data);
		});
		#else
		return cancel();
		#end
	}

	public function save(data:Resource, filter:String = null, defaultPath:String = null, title:String = null, type:String = "application/octet-stream"):Bool
	{
		if (data == null) return cancel();
		#if (openfl_flight_native_host && openfl_flight_desktop_dialog && (hl || cpp))
		return show(SAVE, filter, defaultPath, title, paths -> {
			final path = paths[0];
			try File.saveBytes(path, data) catch (_:Dynamic)
			{
				cancel();
				return;
			}
			onSave.dispatch(path);
		});
		#elseif (js && html5)
		final bytes:Bytes = data;
		final mime = Image.__imageMime(bytes, true);
		final extension = switch (mime)
		{
			case "image/png": ".png";
			case "image/jpeg": ".jpg";
			case "image/gif": ".gif";
			case "image/webp": ".webp";
			case _: "";
		};
		final name = defaultPath == null ? "download" + extension : Path.withoutDirectory(defaultPath);
		WebFileDownload.save(bytes, bytes.length, name, mime ?? type);
		onSave.dispatch(name);
		return true;
		#else
		return cancel();
		#end
	}

	#if (openfl_flight_native_host && openfl_flight_desktop_dialog && (hl || cpp))
	private function show(type:FileDialogType, filter:String, defaultPath:String, title:String, selected:Array<String>->Void):Bool
	{
		final mode:DesktopFileDialogMode = switch (type)
		{
			case OPEN, OPEN_MULTIPLE: OPEN;
			case SAVE: SAVE;
			case OPEN_DIRECTORY: FOLDER;
		};
		#if linux
		title = title ?? switch (type)
		{
			case OPEN: "Open File";
			case OPEN_MULTIPLE: "Open Files";
			case SAVE: "Save File";
			case OPEN_DIRECTORY: "Open Directory";
		};
		#end
		var startPath = defaultPath == null || defaultPath == "" ? Sys.getCwd() : defaultPath;
		if (FileSystem.exists(startPath) && FileSystem.isDirectory(startPath)) startPath = Path.addTrailingSlash(startPath);
		final filters = filter == null || filter == "" ? null : [
			{description: filter, extension: filter},
			{description: "All files", extension: "*"}
		];
		if (DesktopServices.showFileDialog(mode, type == OPEN_MULTIPLE, filters, (paths, error) -> {
			if (error == null && paths.length > 0) selected(paths); else cancel();
		}, title, startPath)) return true;
		return cancel();
	}
	#end

	private function cancel():Bool
	{
		onCancel.dispatch();
		return false;
	}
}
