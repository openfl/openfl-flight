package lime.system;

import lime._internal.flight.ClipboardText;
import lime.app.Event;
#if (lime >= "8.4.0")
import haxe.io.Bytes;
import lime.graphics.Image;
#if (js && html5)
import lime._internal.backend.html5.HTML5Clipboard;
#end
#end

/**
	Reads and writes the system clipboard: its text, and with `hasFormat`,
	`getData` and `setData` its HTML, rich text, URL, files and images.
	Availability of the other formats: Windows, macOS, and Linux with GTK 3,
	through native-desktop. HTML5 writes text, HTML and images with the
	browser's Clipboard API, which needs a secure context and a user action,
	and reads what the last paste into the page held, as browsers only give
	pages the clipboard then; `onUpdate` is dispatched once a pasted image
	is ready. Other targets only have text.
**/
class Clipboard
{
	/**
		Dispatched when the clipboard text changes.
	**/
	public static var onUpdate = new Event<Void->Void>();

	/**
		The text currently stored in the clipboard.
	**/
	public static var text(get, set):String;
	#if (js && html5)
	@:noCompletion private static var _text(get, never):String;

	private static inline function get__text():String return ClipboardText.read();
	#end

	#if (lime >= "8.4.0")
	// What setData has set since the last clear, which is all written at once, as the systems replace the
	// whole clipboard when it is set
	@:noCompletion private static var __items:Map<Int, Dynamic> = new Map();

	#if openfl_flight_desktop_clipboard_formats
	// The types each format is written and read as, the first preferred, as native-desktop and browsers name them
	@:noCompletion private static final __textTypes = ["text/plain;charset=utf-8", "text/plain", "UTF8_STRING", "STRING", "TEXT"];
	@:noCompletion private static final __htmlTypes = ["text/html"];
	@:noCompletion private static final __richTextTypes = ["text/rtf", "application/rtf"];
	@:noCompletion private static final __urlTypes = ["text/x-moz-url"];
	@:noCompletion private static final __fileTypes = ["text/uri-list", "x-special/gnome-copied-files"];
	@:noCompletion private static final __imageTypes = ["image/png"];
	#end
	#end

	private static function __init__():Void
	{
		ClipboardText.observe(_ -> onUpdate.dispatch());
	}

	// The desktop clipboard is the services', which the application holds from the first use, so the clipboard is
	// the system's before a window opens, as Lime's SDL clipboard is
	@:noCompletion private static inline function __attach():Void
	{
		#if (openfl_flight_native_host && openfl_flight_desktop_text && (hl || cpp) && !macro)
		final services = @:privateAccess lime.app.Application.current?.__retainDesktopServices();
		if (services != null) ClipboardText.attachDesktop(services.handle);
		#end
	}

	#if (lime >= "8.4.0")
	/**
		Empties the clipboard, and forgets what `setData` set.
	**/
	public static function clear():Void
	{
		__attach();
		__items = new Map();
		#if (js && html5)
		HTML5Clipboard.write(__items);
		#else
		#if openfl_flight_desktop_clipboard_formats
		if (!ClipboardText.hasFormats() || !ClipboardText.setItems([]))
		#end
		ClipboardText.write("");
		#end
		ClipboardText.read();
	}

	/**
		The clipboard's data in `format`, or `null` when it holds none: a
		`String`, an `Array<String>` of paths for `FILE_LIST`, or an `Image`.
	**/
	public static function getData(format:ClipboardFormat):Dynamic
	{
		if (format == TEXT) return text;
		__attach();
		#if (js && html5)
		return HTML5Clipboard.getData(format);
		#elseif openfl_flight_desktop_clipboard_formats
		if (!ClipboardText.hasFormats()) return null;
		final found = __read(__typesOf(format));
		if (found == null) return null;
		return switch (format)
		{
			case FILE_LIST: __readFileList(found.type, found.data);
			case IMAGE: __readImage(found.data);
			case URL: __readURL(found.data);
			default: found.data.toString();
		}
		#else
		return null;
		#end
	}

	/**
		Whether the clipboard holds data in `format`.
	**/
	public static function hasFormat(format:ClipboardFormat):Bool
	{
		#if (js && html5)
		return HTML5Clipboard.hasFormat(format);
		#else
		if (format == TEXT) return text != null;
		__attach();
		#if openfl_flight_desktop_clipboard_formats
		if (ClipboardText.hasFormats())
		{
			for (type in __typesOf(format))
			{
				if (ClipboardText.hasData(type)) return true;
			}
		}
		#end
		return false;
		#end
	}

	/**
		Puts `data` on the clipboard in `format`, beside what `setData` set
		since the last `clear`, which is written again with it. Setting `text`
		replaces it all. Returns whether the system took it. Data that isn't of
		its format's type, an `Image` for `IMAGE` or an `Array<String>` of
		paths for `FILE_LIST`, is refused with `false`, and nothing is kept.
	**/
	public static function setData(format:ClipboardFormat, data:Dynamic):Bool
	{
		if (!__isOfFormat(format, data)) return false;
		__attach();
		__items.set(format, data);
		#if (js && html5)
		var result = HTML5Clipboard.write(__items);
		#else
		var result = false;
		#if openfl_flight_desktop_clipboard_formats
		if (ClipboardText.hasFormats()) result = ClipboardText.setItems(__encodeItems(__items));
		#end
		// Where only text is supported
		if (!result && format == TEXT) ClipboardText.write(data);
		#end
		ClipboardText.read();
		return result || format == TEXT;
	}

	// The paths of a file list as the native bindings give it, one to a line, with each one's backslashes and line
	// breaks escaped, as a path on Linux or macOS can hold a line break (#2618)
	@:noCompletion private static function __splitFileList(text:String):Array<String>
	{
		if (text == null) return null;
		if (text == "") return [];

		var files = [];
		for (line in text.split("\n"))
		{
			var escape = line.indexOf("\\");
			if (escape < 0)
			{
				files.push(line);
				continue;
			}

			var path = new StringBuf();
			var start = 0;
			while (escape > -1 && escape + 1 < line.length)
			{
				path.add(line.substring(start, escape));
				path.add(line.charAt(escape + 1) == "n" ? "\n" : line.charAt(escape + 1));
				start = escape + 2;
				escape = line.indexOf("\\", start);
			}
			path.add(line.substr(start));
			files.push(path.toString());
		}
		return files;
	}

	// Whether data can be written as format: an Image for IMAGE, an array of paths for FILE_LIST, and anything else as
	// its text. setData() takes Dynamic, so what doesn't fit compiles, and encoding it would throw (#2728)
	@:noCompletion private static function __isOfFormat(format:ClipboardFormat, data:Dynamic):Bool
	{
		if (data == null) return false;

		switch (format)
		{
			case FILE_LIST:
				if (!Std.isOfType(data, Array)) return false;
				var files:Array<Dynamic> = data;
				for (file in files)
				{
					if (!Std.isOfType(file, String)) return false;
				}
				return true;

			case IMAGE:
				// An image without a buffer has no pixels to write
				return Std.isOfType(data, Image) && (data : Image).buffer != null;

			default:
				return true;
		}
	}

	#if openfl_flight_desktop_clipboard_formats
	@:noCompletion private static function __typesOf(format:ClipboardFormat):Array<String>
	{
		return switch (format)
		{
			case TEXT: __textTypes;
			case HTML: __htmlTypes;
			case RICH_TEXT: __richTextTypes;
			case URL: __urlTypes;
			case FILE_LIST: __fileTypes;
			case IMAGE: __imageTypes;
			default: [];
		}
	}

	@:noCompletion private static function __read(types:Array<String>):{type:String, data:Bytes}
	{
		for (type in types)
		{
			if (!ClipboardText.hasData(type)) continue;
			final data = ClipboardText.getData(type);
			if (data != null) return {type: type, data: data};
		}
		return null;
	}

	// Each item under its format's types, as other applications read them
	@:noCompletion private static function __encodeItems(items:Map<Int, Dynamic>):Array<{mime:String, data:Bytes}>
	{
		final encoded = [];
		for (format in items.keys())
		{
			final value:Dynamic = items.get(format);
			switch ((format : ClipboardFormat))
			{
				case TEXT:
					var text = Std.string(value);
					// The clipboard holds C strings, so the text ends at its first NUL, as for Clipboard.text
					final terminator = text.indexOf("\x00");
					if (terminator >= 0) text = text.substr(0, terminator);
					final data = Bytes.ofString(text);
					for (type in __textTypes) encoded.push({mime: type, data: data});
				case FILE_LIST:
					final files:Array<String> = value;
					final uris = [for (file in files) "file://" + __escapePath(file)];
					encoded.push({mime: "text/uri-list", data: Bytes.ofString([for (uri in uris) uri + "\r\n"].join(""))});
					encoded.push({mime: "x-special/gnome-copied-files", data: Bytes.ofString("copy\n" + uris.join("\n"))});
				case IMAGE:
					final image:Image = value;
					final png = image.encode(PNG);
					if (png != null) encoded.push({mime: "image/png", data: png});
				case URL:
					// As browsers write it: UTF-16, the URL and then its title
					final url = Std.string(value);
					encoded.push({mime: "text/x-moz-url", data: __utf16(url + "\n" + url)});
				default:
					final data = Bytes.ofString(Std.string(value));
					for (type in __typesOf(format)) encoded.push({mime: type, data: data});
			}
		}
		return encoded;
	}

	// A path's bytes in a file URI, with each one outside the unreserved characters and "/" escaped
	@:noCompletion private static function __escapePath(path:String):String
	{
		final bytes = Bytes.ofString(path);
		final buffer = new StringBuf();
		for (i in 0...bytes.length)
		{
			final byte = bytes.get(i);
			final kept = (byte >= "a".code && byte <= "z".code) || (byte >= "A".code && byte <= "Z".code)
				|| (byte >= "0".code && byte <= "9".code) || byte == "-".code || byte == ".".code || byte == "_".code
				|| byte == "~".code || byte == "/".code;
			if (kept) buffer.addChar(byte) else buffer.add("%" + StringTools.hex(byte, 2));
		}
		return buffer.toString();
	}

	@:noCompletion private static function __unescape(text:String):String
	{
		final output = new haxe.io.BytesBuffer();
		final bytes = Bytes.ofString(text);
		var i = 0;
		while (i < bytes.length)
		{
			final byte = bytes.get(i);
			final code = byte == "%".code && i + 2 < bytes.length ? (__hexDigit(bytes.get(i + 1)) << 4) | __hexDigit(bytes.get(i + 2)) : -1;
			if (code >= 0 && code < 256)
			{
				output.addByte(code);
				i += 3;
			}
			else
			{
				output.addByte(byte);
				i++;
			}
		}
		return output.getBytes().toString();
	}

	// A hex digit's value, or a value no byte has
	@:noCompletion private static function __hexDigit(char:Int):Int
	{
		if (char >= "0".code && char <= "9".code) return char - "0".code;
		if (char >= "a".code && char <= "f".code) return char - "a".code + 10;
		if (char >= "A".code && char <= "F".code) return char - "A".code + 10;
		return 0x1000;
	}

	@:noCompletion private static function __readFileList(type:String, data:Bytes):Array<String>
	{
		final files = [];
		final lines = data.toString().split("\n");
		// GNOME's list starts with what was done to the files
		if (type == "x-special/gnome-copied-files" && lines.length > 0) lines.shift();
		for (line in lines)
		{
			line = StringTools.trim(line);
			if (line == "" || StringTools.startsWith(line, "#")) continue;
			if (!StringTools.startsWith(line, "file://")) continue;
			var path = line.substr(7);
			// A host before the path, as in file://localhost/
			if (!StringTools.startsWith(path, "/"))
			{
				final slash = path.indexOf("/");
				if (slash < 0) continue;
				path = path.substr(slash);
			}
			files.push(__unescape(path));
		}
		return files;
	}

	@:noCompletion private static function __readImage(data:Bytes):Image
	{
		final image = Image.fromBytes(data);
		if (image == null || image.width <= 0 || image.height <= 0) return null;
		return image;
	}

	@:noCompletion private static function __readURL(data:Bytes):String
	{
		// UTF-16 as browsers write it, or UTF-8
		var utf16 = data.length >= 2 && data.length % 2 == 0;
		if (utf16)
		{
			utf16 = false;
			var i = 1;
			while (i < data.length)
			{
				if (data.get(i) == 0)
				{
					utf16 = true;
					break;
				}
				i += 2;
			}
		}
		var text = utf16 ? __fromUtf16(data) : data.toString();
		final end = text.indexOf("\n");
		if (end >= 0) text = text.substr(0, end);
		return StringTools.trim(text);
	}

	@:noCompletion private static function __utf16(text:String):Bytes
	{
		final output = new haxe.io.BytesBuffer();
		for (code in new haxe.iterators.StringIteratorUnicode(text))
		{
			if (code >= 0x10000)
			{
				final offset = code - 0x10000;
				final high = 0xD800 + (offset >> 10);
				final low = 0xDC00 + (offset & 0x3FF);
				output.addByte(high & 0xFF);
				output.addByte(high >> 8);
				output.addByte(low & 0xFF);
				output.addByte(low >> 8);
			}
			else
			{
				output.addByte(code & 0xFF);
				output.addByte(code >> 8);
			}
		}
		return output.getBytes();
	}

	@:noCompletion private static function __fromUtf16(data:Bytes):String
	{
		final buffer = new StringBuf();
		var i = 0;
		// A byte order mark, as some write
		if (data.length >= 2 && data.get(0) == 0xFF && data.get(1) == 0xFE) i = 2;
		while (i + 1 < data.length)
		{
			var code = data.get(i) | (data.get(i + 1) << 8);
			i += 2;
			if (code >= 0xD800 && code < 0xDC00 && i + 1 < data.length)
			{
				final low = data.get(i) | (data.get(i + 1) << 8);
				if (low >= 0xDC00 && low < 0xE000)
				{
					code = 0x10000 + ((code - 0xD800) << 10) + (low - 0xDC00);
					i += 2;
				}
			}
			if (code == 0) break;
			buffer.addChar(code);
		}
		return buffer.toString();
	}
	#end
	#end

	private static function get_text():String
	{
		__attach();
		return ClipboardText.read();
	}

	private static function set_text(value:String):String
	{
		__attach();
		#if (lime >= "8.4.0")
		// Setting the text replaces the clipboard, and what setData set with it
		__items = new Map();
		if (value != null) __items.set(ClipboardFormat.TEXT, value);
		#end
		ClipboardText.write(value);
		return value;
	}
}
