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
		events (0x101 to 0x106) go to SDL's queue for Flight's host. Lime's screen keyboard event (SDL_USEREVENT, 0x8000,
		named by `text`) reaches the window on the loop's next pass. Other events are not pushed.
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
			// Lime's own events, as SDL_USEREVENT and their name: the keyboard on the screen (a the Lime window ID, or 0
			// for the window with the keyboard focus, b whether it is shown, x, y, z and c its area)
			case 0x8000 if (text == "screenKeyboard"):
				NativeApplication.pushScreenKeyboard(a, b != 0, Std.int(x), Std.int(y), Std.int(z), c);
			#if openfl_flight_desktop_keyboard_text_input
			// SDL 2's StopTextInput disables SDL_TEXTINPUT and SDL_TEXTEDITING but not SDL_TEXTEDITING_EXT, so Lime
			// still takes a long composition while text input is off. Flight's host takes text only while text input
			// is on (lime-flight turns it on and off as Lime does SDL's), so that one comes to the window on the loop's
			// next turn, as SDL's queue gives it; a short one is dropped, as SDL drops it
			case 0x302, 0x305 if (!textInputOn(a)):
				type == 0x305 && pushStoppedComposition(a, b, c, text);
			#end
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

	/**
		Lime's test-only hook that reads the primary display's ICC profile as SDL does for each window. Stock reads it
		only on Windows and returns false elsewhere; lime-flight builds only Linux here, so it reads nothing
	**/
	public static function lime_system_test_read_icc_profile():Bool
	{
		return false;
	}

	#if (lime >= "8.4.0-rc.1")
	/**
		Opens a capture device as stock's native call does, past `ALC.captureOpenDevice`, so Lime never learns the
		size of its frames and refuses every read from it (lime#2748). Lime 8.4's ALCCaptureTest opens one this way.
	**/
	public static function lime_alc_capture_open_device(devicename:String, frequency:Int, format:Int, buffersize:Int):Dynamic
	{
		return @:privateAccess lime.media.openal.ALC.__captureOpen(devicename, frequency, format, buffersize, 0);
	}

	/*
		Lime 8.4's voice processing capture, which AudioInput records with while processing is asked for. Stock opens
		one on Windows, macOS, iOS and Android; on Linux VoiceCapture::Open returns null, leaving echo cancellation to
		the sound server, and AudioInput then records through OpenAL. lime-flight builds only Linux here, so none opens
	*/
	public static function lime_voice_capture_open(deviceName:String, sampleRate:Int, channels:Int, bitsPerSample:Int, bufferFrames:Int,
			processing:Int):lime.system.CFFIPointer
	{
		return null;
	}

	public static function lime_voice_capture_close(handle:lime.system.CFFIPointer):Void {}

	public static function lime_voice_capture_get_available(handle:lime.system.CFFIPointer):Int
	{
		return 0;
	}

	public static function lime_voice_capture_get_processing(handle:lime.system.CFFIPointer):Int
	{
		return 0;
	}

	public static function lime_voice_capture_is_connected(handle:lime.system.CFFIPointer):Bool
	{
		return false;
	}

	public static function lime_voice_capture_read(handle:lime.system.CFFIPointer, buffer:Dynamic, frames:Int):Int
	{
		return 0;
	}

	public static function lime_voice_capture_start(handle:lime.system.CFFIPointer):Bool
	{
		return false;
	}

	public static function lime_voice_capture_stop(handle:lime.system.CFFIPointer):Void {}
	#end

	#if (lime >= "8.4.0-rc.1" && !lime_vulkan)
	/*
		Lime 8.4's Vulkan calls that its classes make outside the lime_vulkan guard. lime-flight does not build Vulkan
		yet, so they answer as stock's natives do when Lime is built without lime-vulkan, and a window is never a
		Vulkan one: no surface, no instance extensions, a zero drawable size and a null loader.
	*/
	private static var lastVKError = "";
	private static var lastVulkanRendererError = "";

	private static inline var NO_VULKAN = "Lime was built without lime-vulkan support";

	public static function lime_window_create_vulkan_surface(handle:Dynamic, instanceHigh:Int, instanceLow:Int):Dynamic
	{
		return null;
	}

	public static function lime_window_get_vulkan_drawable_size(handle:Dynamic):Dynamic
	{
		return {width: 0, height: 0};
	}

	public static function lime_window_get_vulkan_instance_extensions(handle:Dynamic):Array<String>
	{
		return [];
	}

	public static function lime_window_get_vulkan_instance_proc_addr(handle:Dynamic):Dynamic
	{
		return {low: 0, high: 0};
	}

	public static function lime_vk_create_instance(handle:Dynamic, applicationName:String):Dynamic
	{
		lastVKError = NO_VULKAN;
		return null;
	}

	public static function lime_vk_destroy_instance(handle:Dynamic, instanceHigh:Int, instanceLow:Int):Void
	{
		lastVKError = NO_VULKAN;
	}

	public static function lime_vk_destroy_surface(handle:Dynamic, instanceHigh:Int, instanceLow:Int, surfaceHigh:Int, surfaceLow:Int):Void
	{
		lastVKError = NO_VULKAN;
	}

	public static function lime_vk_get_physical_devices(handle:Dynamic, instanceHigh:Int, instanceLow:Int, surfaceHigh:Int, surfaceLow:Int):Dynamic
	{
		lastVKError = NO_VULKAN;
		return [];
	}

	public static function lime_vk_get_last_error():Dynamic
	{
		return lastVKError;
	}

	public static function lime_vulkan_renderer_create(handle:Dynamic, applicationName:String):lime.system.CFFIPointer
	{
		lastVulkanRendererError = NO_VULKAN;
		return null;
	}

	public static function lime_vulkan_renderer_destroy(handle:Dynamic):Void {}

	public static function lime_vulkan_renderer_get_info(handle:Dynamic):Dynamic
	{
		return "";
	}

	public static function lime_vulkan_renderer_get_last_error():Dynamic
	{
		return lastVulkanRendererError;
	}

	public static function lime_vulkan_renderer_clear_overlay(handle:Dynamic):Bool
	{
		lastVulkanRendererError = NO_VULKAN;
		return false;
	}

	public static function lime_vulkan_renderer_render(handle:Dynamic, red:Float, green:Float, blue:Float, alpha:Float):Bool
	{
		lastVulkanRendererError = NO_VULKAN;
		return false;
	}

	public static function lime_vulkan_renderer_resize(handle:Dynamic):Bool
	{
		lastVulkanRendererError = NO_VULKAN;
		return false;
	}

	public static function lime_vulkan_renderer_set_overlay(handle:Dynamic, bytes:Dynamic, width:Int, height:Int, x:Int, y:Int):Bool
	{
		lastVulkanRendererError = NO_VULKAN;
		return false;
	}
	#end

	#if (lime >= "8.4.0-rc.1" && lime_webview)
	/** Runs the web engines' own work, as Lime's binding does, which Lime's suite calls while it waits on a view **/
	public static function lime_web_view_process_events():Void
	{
		flighthost.WebViews.processEvents();
	}
	#end

	/** Whether SDL made the window whose backend handle is given transparent **/
	public static function lime_window_get_transparent(handle:Dynamic):Bool
	{
		final window = Std.downcast(handle, Window);
		final desktop = window == null ? null : Std.downcast(window.host.operations.identity, flighthost.DesktopWindow);
		final transparent = desktop == null ? null : desktop.query(4);
		return transparent != null && transparent[0] == 1;
	}

	#if openfl_flight_desktop_keyboard_text_input
	private static function textInputOn(windowID:Int):Bool
	{
		final application = lime.app.Application.current;
		final window = application == null ? null : @:privateAccess application.__windowByID.get(windowID);
		return window == null || window.textInputEnabled;
	}

	private static function pushStoppedComposition(windowID:Int, start:Int, length:Int, text:String):Bool
	{
		if (desktopWindow(windowID) == null) return false;
		haxe.Timer.delay(() -> {
			final application = lime.app.Application.current;
			final window = application == null ? null : @:privateAccess application.__windowByID.get(windowID);
			if (window != null) window.host.textEdit.dispatch({text: text, start: start, length: length});
		}, 0);
		return true;
	}
	#end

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

	#if (lime >= "8.4.0-rc.1")
	// Lime 8.4's menus, tray icons and dock icon, which Lime's own backends (NativeMenu, NativeTrayIcon,
	// NativeDockIcon) reach through these calls. No Flight desktop host has a native menu, tray icon or dock icon:
	// on Linux, Lime 8.4 makes them with GTK, which lime-flight does not link (ruled), so they report what Lime's
	// binding reports without GTK: no support, and nothing installed, shown or made.

	public static function lime_menu_get_support():Int return 0;

	public static function lime_menu_get_application_menu(data:Dynamic):Dynamic return null;

	public static function lime_menu_get_open_event(index:Int):Int return 0;

	public static function lime_menu_set_open_callback(callback:Dynamic):Void {}

	public static function lime_menu_set_open_items(data:Dynamic):Void {}

	public static function lime_dock_icon_bounce(critical:Bool):Void {}

	public static function lime_dock_icon_is_supported():Bool return false;

	public static function lime_dock_icon_set_icon(buffer:Dynamic):Void {}

	public static function lime_dock_icon_set_menu(data:Dynamic):Bool return false;

	public static function lime_tray_icon_close(handle:Dynamic):Void {}

	public static function lime_tray_icon_create():Dynamic return null;

	public static function lime_tray_icon_get_id(handle:Dynamic):Int return -1;

	public static function lime_tray_icon_is_supported():Bool return false;

	public static function lime_tray_icon_popup_menu(handle:Dynamic, data:Dynamic):Int return 0;

	public static function lime_tray_icon_set_icon(handle:Dynamic, buffer:Dynamic):Void {}

	public static function lime_tray_icon_set_menu(handle:Dynamic, data:Dynamic):Bool return false;

	public static function lime_tray_icon_set_tooltip(handle:Dynamic, tooltip:String):Void {}

	// Lime 8.4's SecureStorage, kept by flighthost's native/secure-storage, carried from Lime's SecureStorage.cpp.
	// The directory is where Windows keeps its files, which Linux doesn't need

	public static function lime_secure_storage_clear(id:String, directory:String):Bool
	{
		return flighthost.SecureStore.clear(id);
	}

	// Fills bytes with the value and gives it back, or gives null where key has none, as Lime's binding does
	public static function lime_secure_storage_get(id:String, directory:String, key:String, bytes:haxe.io.Bytes):haxe.io.Bytes
	{
		final value = flighthost.SecureStore.get(id, key);
		if (value == null || bytes == null) return null;
		@:privateAccess
		{
			bytes.b = value.b;
			bytes.length = value.length;
		}
		return bytes;
	}

	public static function lime_secure_storage_is_supported():Bool
	{
		// Asked once, as Lime's binding asks the Secret Service once
		if (__secureStorageSupported == null) __secureStorageSupported = flighthost.SecureStore.isSupported();
		return __secureStorageSupported;
	}

	public static function lime_secure_storage_remove(id:String, directory:String, key:String):Bool
	{
		return flighthost.SecureStore.remove(id, key);
	}

	public static function lime_secure_storage_set(id:String, directory:String, key:String, bytes:haxe.io.Bytes):Bool
	{
		return flighthost.SecureStore.set(id, key, bytes);
	}

	private static var __secureStorageSupported:Null<Bool>;

	// Lime 8.4's local sockets dispatch each event they poll through the handler registered here, as Lime's own
	// suite registers it and pumps them (NativeLocalSocket)

	public static function lime_local_socket_event_manager_register(callback:Void->Void, eventObject:Dynamic):Void
	{
		NativeLocalSocket.registerEvents(callback, eventObject);
	}

	public static function lime_local_socket_update():Void
	{
		NativeLocalSocket.update();
	}

	// Lime 8.4's secure random source, which WebSockets take a client's masks and key from and Lime's suite calls
	public static function lime_system_get_secure_random_bytes(buffer:haxe.io.Bytes, offset:Int, length:Int):Bool
	{
		return flighthost.SystemFiles.secureRandom(buffer, offset, length);
	}
	#end
}
#else
/** Lime's classes import this on every target, as stock's NativeCFFI exists on every target **/
@:noCompletion class NativeCFFI {}
#end
