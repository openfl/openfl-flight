package lime._internal.backend.native;

#if (openfl_flight_native_host && (hl || cpp))
import flighthost.NativeGLCommands;
import lime.ui.Window;

/**
	Lime's native CFFI bindings do not exist on lime-flight, which calls Flight directly. This holds only the
	calls measured in use by code that reaches past Lime's public API: the Lime 8.4 suite's OpenGLTest makes a
	window's OpenGL context current through `lime_window_context_make_current` in a helper most of its cases use,
	and Lime's own `Deflate` compresses through `lime_deflate_compress_level` and `lime_deflate_decompress`, which
	its HashLinkBytesTest calls directly.
**/
@:noCompletion
@:access(lime.ui.Window)
class NativeCFFI
{
	/** Makes the OpenGL context of the window whose backend handle is given current, as Lime's binding does **/
	public static function lime_window_context_make_current(handle:Dynamic):Void
	{
		final window = Std.downcast(handle, Window);
		if (window == null || window.context == null || window.context.gl == null) return;
		(window.context.gl : NativeGLCommands).makeCurrent();
	}

	#if (lime >= "8.4.0-rc.1" && openfl_flight_desktop_window)
	/**
		Pushes an event as SDL would queue it, which the application's loop then takes as it takes SDL's own, as
		Lime's binding does for its suite. SDL 2's numbers are taken: display events (0x150, with `a` the display, `b`
		the kind and `c` the orientation) go to SDL's queue for the display watch; text editing (0x302 and 0x305, with
		`a` the Lime window ID, `b` the start, `c` the length and `text`) and the application's background and foreground
		events (0x101 to 0x106) go to SDL's queue for Flight's host. Other events are not pushed.
	**/
	public static function lime_application_test_push_event(type:Int, a:Int, b:Int, c:Int, x:Float, y:Float, z:Float, text:String):Bool
	{
		return switch (type)
		{
			#if openfl_flight_desktop_display_orientation
			case 0x150:
				// SDL 2's display events: 1 orientation, 2 connected, 3 disconnected, 4 moved
				final kind = switch (b)
				{
					case 1: 0;
					case 2, 3, 4: b;
					default: -1;
				};
				kind >= 0 && flighthost.DesktopDisplayOrientation.push(kind, a, c);
			#end
			case 0x101, 0x102, 0x103, 0x104, 0x105, 0x106:
				flighthost.FlightDesktopWindowGeometry.pushApplicationEvent(type);
			case 0x302, 0x305:
				final desktop = desktopWindow(a);
				desktop != null && desktop.pushEvent(type, b, c, text);
			#if openfl_flight_desktop_gamepad_control
			// A gamepad's touchpad (0x656 to 0x658: a the gamepad, b the touchpad, c the finger, z the pressure) or
			// sensor (0x659: b the sensor, x, y and z its readings)
			case 0x656, 0x657, 0x658, 0x659:
				flighthost.DesktopGamepadInput.pushEvent(type, a, b, c, x, y, z);
			#end
			default:
				false;
		}
	}

	#if openfl_flight_desktop_gamepad_control
	/** Attaches a virtual gamepad, which keeps the light color and rumble it is told to use, and gives its id, or -1 **/
	public static function lime_gamepad_attach_virtual():Int
	{
		return flighthost.DesktopGamepadInput.control(-1, flighthost.DesktopGamepadInput.GamepadControl.ATTACH_VIRTUAL);
	}

	public static function lime_gamepad_detach_virtual(id:Int):Void
	{
		flighthost.DesktopGamepadInput.control(id, flighthost.DesktopGamepadInput.GamepadControl.DETACH_VIRTUAL);
	}

	/** What a virtual gamepad was told, as Lime gives it: led, lowRumble, highRumble, leftRumble and rightRumble **/
	public static function lime_gamepad_get_virtual_output(id:Int):Dynamic
	{
		final input = flighthost.DesktopGamepadInput;
		final led = input.control(id, flighthost.DesktopGamepadInput.GamepadControl.VIRTUAL_LED);
		if (led < -1) return null;
		return {
			led: led,
			lowRumble: input.control(id, flighthost.DesktopGamepadInput.GamepadControl.VIRTUAL_LOW_RUMBLE),
			highRumble: input.control(id, flighthost.DesktopGamepadInput.GamepadControl.VIRTUAL_HIGH_RUMBLE),
			leftRumble: input.control(id, flighthost.DesktopGamepadInput.GamepadControl.VIRTUAL_LEFT_RUMBLE),
			rightRumble: input.control(id, flighthost.DesktopGamepadInput.GamepadControl.VIRTUAL_RIGHT_RUMBLE)
		};
	}
	#end

	/**
		The window's fullscreen as SDL 2 flagged it, which Lime's suite reads: 0x1 exclusive fullscreen at a display mode,
		0x1001 fullscreen on the desktop, 0 none
	**/
	public static function lime_application_test_window_flags(windowID:Int):Int
	{
		final desktop = desktopWindow(windowID);
		final flags = desktop == null ? null : desktop.query(5);
		return flags == null ? 0 : Std.int(flags[0]);
	}

	/** Whether SDL made the window whose backend handle is given transparent **/
	public static function lime_window_get_transparent(handle:Dynamic):Bool
	{
		final window = Std.downcast(handle, Window);
		final desktop = window == null ? null : Std.downcast(window.host.operations.identity, flighthost.DesktopWindow);
		final transparent = desktop == null ? null : desktop.query(4);
		return transparent != null && transparent[0] == 1;
	}

	private static function desktopWindow(windowID:Int):flighthost.DesktopWindow
	{
		final application = lime.app.Application.current;
		final window = application == null ? null : @:privateAccess application.__windowByID.get(windowID);
		return window == null ? null : Std.downcast(window.host.operations.identity, flighthost.DesktopWindow);
	}
	#end

	#if (lime >= "8.4.0-rc.1")
	/**
		The clipboard's text as Lime's binding gives it, or null without any: the suite's ClipboardFormatTest reads it
		through the binding on HashLink, to see that what each read copies is collected.
	**/
	public static function lime_clipboard_get_text():#if hl hl.Bytes #else String #end
	{
		final text = flighthost.ClipboardText.read();
		#if hl
		return text == null ? null : @:privateAccess text.toUtf8();
		#else
		return text;
		#end
	}

	/**
		The directory of `type` (Lime's SystemDirectory) for `company` and `file`, as Lime's binding: the suite's
		CacheDirectoryTest reads the cache directory through it after changing XDG_CACHE_HOME, which System, keeping
		the path it read first, would not see. The cache directory (6), application storage (1), the desktop (2) and
		documents (3) folders, which UserDirectoryTest reads the same way, and the user folder (5) are given.
	**/
	public static function lime_system_get_directory(type:Int, company:String, file:String):#if hl hl.Bytes #else String #end
	{
		final path = switch (type)
		{
			case 6: flighthost.SystemPaths.cacheDirectory(null, company, file);
			case 1: flighthost.SystemPaths.applicationStorageDirectory(["company" => company, "file" => file]);
			case 2: flighthost.SystemPaths.specialDirectory("Desktop");
			case 3: flighthost.SystemPaths.specialDirectory("Documents");
			case 5: flighthost.SystemPaths.specialDirectory();
			default: null;
		}
		#if hl
		return path == null ? null : @:privateAccess path.toUtf8();
		#else
		return path;
		#end
	}
	#end

	#if (hl || cpp)
	/**
		Lime's binding behind `Font.renderGlyphs()`: each glyph at the face's size as `renderGlyph()` renders it, as a
		count and then, for each glyph with pixels, its index, width, height, left and top and its RGBA pixels
	**/
	public static function lime_font_render_glyphs(src:Dynamic, indices:#if hl hl.NativeArray<Int> #else Array<Int> #end, bytes:haxe.io.Bytes):haxe.io.Bytes
	{
		final face = Std.downcast(src, flighthost.CairoImageContext.NativeFreeTypeFont);
		if (face == null || indices == null) return bytes;
		final output = new haxe.io.BytesBuffer();
		var count = 0;
		for (i in 0...indices.length)
		{
			final raster = face.renderGlyph(indices[i], -1, 0);
			if (raster == null) continue;
			output.addInt32(indices[i]);
			output.addInt32(raster.width);
			output.addInt32(raster.height);
			output.addInt32(raster.x);
			output.addInt32(raster.y);
			output.add(raster.pixels);
			count++;
		}
		if (count == 0) return bytes;
		final result = haxe.io.Bytes.alloc(4 + output.length);
		result.setInt32(0, count);
		result.blit(4, output.getBytes(), 0, result.length - 4);
		return result;
	}
	#end

	/** Raw deflate at `level` (-1 for the default), as Lime's binding; `result` only lends memory there **/
	public static function lime_deflate_compress_level(data:haxe.io.Bytes, result:haxe.io.Bytes, level:Int):haxe.io.Bytes
	{
		return data == null ? null : lime._internal.format.Deflate.compress(data, level);
	}

	public static function lime_deflate_decompress(data:haxe.io.Bytes, result:haxe.io.Bytes):haxe.io.Bytes
	{
		return data == null ? null : lime._internal.format.Deflate.decompress(data);
	}
}
#end
