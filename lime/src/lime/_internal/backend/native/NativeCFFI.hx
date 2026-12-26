package lime._internal.backend.native;

#if (openfl_flight_native_host && (hl || cpp))
import lime._internal.flight.NativeGLCommands;
import haxe.io.Bytes;
import lime.ui.Window;

/**
	Lime's native CFFI bindings do not exist on lime-flight, which calls Flight directly. This holds only the
	calls measured in use by code that reaches past Lime's public API: the Lime 8.4 suite's OpenGLTest makes a
	window's OpenGL context current through `lime_window_context_make_current` in a helper most of its cases use,
	and Lime's own `Deflate` compresses through `lime_deflate_compress_level` and `lime_deflate_decompress`, which
	its HashLinkBytesTest calls directly. Its FinalizerTest counts the Vorbis files not yet freed through
	`lime_vorbis_file_test_live_count`.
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
		final gl:NativeGLCommands = window.context.gl;
		gl.makeCurrent();
		NativeOpenGLRenderContext.selected = gl;
	}

	#if openfl_flight_desktop_audio
	/** The Vorbis files opened and not yet freed, which Lime's binding counts for its finalizer tests **/
	private static function lime_vorbis_file_test_live_count():Int
	{
		return lime._internal.flight.NativeVorbisAbi.liveCount();
	}
	#end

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
				kind >= 0 && lime._internal.flight.DesktopDisplayOrientation.push(kind, a, c);
			#end
			case 0x101, 0x102, 0x103, 0x104, 0x105, 0x106:
				lime._internal.flight.FlightDesktopWindowGeometry.pushApplicationEvent(type);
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
				lime._internal.flight.DesktopGamepadInput.pushEvent(type, a, b, c, x, y, z);
			#end
			default:
				false;
		}
	}

	#if openfl_flight_desktop_gamepad_control
	/** Attaches a virtual gamepad, which keeps the light color and rumble it is told to use, and gives its id, or -1 **/
	public static function lime_gamepad_attach_virtual():Int
	{
		return lime._internal.flight.DesktopGamepadInput.control(-1, lime._internal.flight.DesktopGamepadInput.GamepadControl.ATTACH_VIRTUAL);
	}

	public static function lime_gamepad_detach_virtual(id:Int):Void
	{
		lime._internal.flight.DesktopGamepadInput.control(id, lime._internal.flight.DesktopGamepadInput.GamepadControl.DETACH_VIRTUAL);
	}

	/** What a virtual gamepad was told, as Lime gives it: led, lowRumble, highRumble, leftRumble and rightRumble **/
	public static function lime_gamepad_get_virtual_output(id:Int):Dynamic
	{
		final input = lime._internal.flight.DesktopGamepadInput;
		final led = input.control(id, lime._internal.flight.DesktopGamepadInput.GamepadControl.VIRTUAL_LED);
		if (led < -1) return null;
		return {
			led: led,
			lowRumble: input.control(id, lime._internal.flight.DesktopGamepadInput.GamepadControl.VIRTUAL_LOW_RUMBLE),
			highRumble: input.control(id, lime._internal.flight.DesktopGamepadInput.GamepadControl.VIRTUAL_HIGH_RUMBLE),
			leftRumble: input.control(id, lime._internal.flight.DesktopGamepadInput.GamepadControl.VIRTUAL_LEFT_RUMBLE),
			rightRumble: input.control(id, lime._internal.flight.DesktopGamepadInput.GamepadControl.VIRTUAL_RIGHT_RUMBLE)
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

	#if (lime >= "8.4.0-rc.1" && lime_vulkan)
	/*
		Lime 8.4's Vulkan calls, declared as Lime declares them, over its Vulkan code carried into lime/native/vulkan
		(lime._internal.flight.VulkanNatives): hxcpp registers them in the application under Lime's names, and HashLink finds them
		in flighthost_vulkan.hdll. The lime_flight_vulkan calls give that code lime-flight's window and the application's vsync mode.
	*/
	#if cpp
	private static var lime_flight_vulkan_window_create = new cpp.Callable<cpp.Object->Bool->cpp.Object>(cpp.Prime._loadPrime("lime",
		"lime_flight_vulkan_window_create", "obo", false));
	private static var lime_flight_vulkan_window_update = new cpp.Callable<cpp.Object->Int->Int->cpp.Void>(cpp.Prime._loadPrime("lime",
		"lime_flight_vulkan_window_update", "oiiv", false));
	private static var lime_flight_vulkan_set_vsync_mode = new cpp.Callable<Int->cpp.Void>(cpp.Prime._loadPrime("lime",
		"lime_flight_vulkan_set_vsync_mode", "iv", false));
	private static var lime_flight_vulkan_window_read_pixels = new cpp.Callable<cpp.Object->Float->Float->Float->Float->Bool->cpp.Object->
		Bool>(cpp.Prime._loadPrime("lime", "lime_flight_vulkan_window_read_pixels", "oddddbob", false));
	private static var lime_flight_vulkan_window_take_pixels = new cpp.Callable<cpp.Object->cpp.Object->Bool>(cpp.Prime._loadPrime("lime",
		"lime_flight_vulkan_window_take_pixels", "oob", false));
	private static var lime_flight_vulkan_window_destroy = new cpp.Callable<cpp.Object->cpp.Void>(cpp.Prime._loadPrime("lime",
		"lime_flight_vulkan_window_destroy", "ov", false));
	#else
	@:hlNative("flighthost_vulkan", "hl_flight_vulkan_window_create") private static function lime_flight_vulkan_window_create(handles:haxe.io.Bytes,
			transparent:Bool):lime.system.CFFIPointer
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_flight_vulkan_window_update") private static function lime_flight_vulkan_window_update(
		handle:lime.system.CFFIPointer, width:Int, height:Int):Void {}

	@:hlNative("flighthost_vulkan", "hl_flight_vulkan_set_vsync_mode") private static function lime_flight_vulkan_set_vsync_mode(vsyncMode:Int):Void {}

	@:hlNative("flighthost_vulkan", "hl_flight_vulkan_window_read_pixels") private static function lime_flight_vulkan_window_read_pixels(
		handle:lime.system.CFFIPointer, x:Float, y:Float, width:Float, height:Float, hasRect:Bool, size:Bytes):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_flight_vulkan_window_take_pixels") private static function lime_flight_vulkan_window_take_pixels(
		handle:lime.system.CFFIPointer, pixels:Bytes):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_flight_vulkan_window_destroy") private static function lime_flight_vulkan_window_destroy(
		handle:lime.system.CFFIPointer):Void {}
	#end

	#if cpp
	private static var lime_window_create_vulkan_surface = new cpp.Callable<cpp.Object->Int->Int->cpp.Object>(cpp.Prime._loadPrime("lime",
		"lime_window_create_vulkan_surface", "oiio", false));
	private static var lime_window_get_vulkan_drawable_size = new cpp.Callable<cpp.Object->cpp.Object>(cpp.Prime._loadPrime("lime",
		"lime_window_get_vulkan_drawable_size", "oo", false));
	private static var lime_window_get_vulkan_instance_extensions = new cpp.Callable<cpp.Object->cpp.Object>(cpp.Prime._loadPrime("lime",
		"lime_window_get_vulkan_instance_extensions", "oo", false));
	private static var lime_window_get_vulkan_instance_proc_addr = new cpp.Callable<cpp.Object->cpp.Object>(cpp.Prime._loadPrime("lime",
		"lime_window_get_vulkan_instance_proc_addr", "oo", false));
	private static var lime_vk_create_instance = new cpp.Callable<cpp.Object->String->cpp.Object>(cpp.Prime._loadPrime("lime", "lime_vk_create_instance",
		"oso", false));
	private static var lime_vk_destroy_instance = new cpp.Callable<cpp.Object->Int->Int->cpp.Void>(cpp.Prime._loadPrime("lime", "lime_vk_destroy_instance",
		"oiiv", false));
	private static var lime_vk_destroy_surface = new cpp.Callable<cpp.Object->Int->Int->Int->Int->cpp.Void>(cpp.Prime._loadPrime("lime",
		"lime_vk_destroy_surface", "oiiiiv", false));
	private static var lime_vk_get_physical_devices = new cpp.Callable<cpp.Object->Int->Int->Int->Int->cpp.Object>(cpp.Prime._loadPrime("lime",
		"lime_vk_get_physical_devices", "oiiiio", false));
	private static var lime_vk_create_device = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->cpp.Object->Int->cpp.Object>(cpp.Prime._loadPrime("lime",
		"lime_vk_create_device", "oiiiiioio", false));
	private static var lime_vk_destroy_device = new cpp.Callable<cpp.Object->Int->Int->Int->Int->cpp.Void>(cpp.Prime._loadPrime("lime",
		"lime_vk_destroy_device", "oiiiiv", false));
	private static var lime_vk_device_wait_idle = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Bool>(cpp.Prime._loadPrime("lime",
		"lime_vk_device_wait_idle", "oiiiib", false));
	private static var lime_vk_queue_wait_idle = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Bool>(cpp.Prime._loadPrime("lime",
		"lime_vk_queue_wait_idle", "oiiiiiib", false));
	private static var lime_vk_create_command_pool = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->cpp.Object>(cpp.Prime._loadPrime("lime",
		"lime_vk_create_command_pool", "oiiiiiio", false));
	private static var lime_vk_destroy_command_pool = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->cpp.Void>(cpp.Prime._loadPrime("lime",
		"lime_vk_destroy_command_pool", "oiiiiiiv", false));
	private static var lime_vk_reset_command_pool = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Bool>(cpp.Prime._loadPrime("lime",
		"lime_vk_reset_command_pool", "oiiiiiiib", false));
	private static var lime_vk_allocate_command_buffer = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->
		cpp.Object>(cpp.Prime._loadPrime("lime", "lime_vk_allocate_command_buffer", "oiiiiiiio", false));
	private static var lime_vk_free_command_buffer = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->
		cpp.Void>(cpp.Prime._loadPrime("lime", "lime_vk_free_command_buffer", "oiiiiiiiiv", false));
	private static var lime_vk_begin_command_buffer = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Bool>(cpp.Prime._loadPrime("lime",
		"lime_vk_begin_command_buffer", "oiiiiiiib", false));
	private static var lime_vk_end_command_buffer = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Bool>(cpp.Prime._loadPrime("lime",
		"lime_vk_end_command_buffer", "oiiiiiib", false));
	private static var lime_vk_reset_command_buffer = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Bool>(cpp.Prime._loadPrime("lime",
		"lime_vk_reset_command_buffer", "oiiiiiiib", false));
	private static var lime_vk_create_semaphore = new cpp.Callable<cpp.Object->Int->Int->Int->Int->cpp.Object>(cpp.Prime._loadPrime("lime",
		"lime_vk_create_semaphore", "oiiiio", false));
	private static var lime_vk_destroy_semaphore = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->cpp.Void>(cpp.Prime._loadPrime("lime",
		"lime_vk_destroy_semaphore", "oiiiiiiv", false));
	private static var lime_vk_create_fence = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->cpp.Object>(cpp.Prime._loadPrime("lime",
		"lime_vk_create_fence", "oiiiiio", false));
	private static var lime_vk_destroy_fence = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->cpp.Void>(cpp.Prime._loadPrime("lime",
		"lime_vk_destroy_fence", "oiiiiiiv", false));
	private static var lime_vk_wait_for_fence = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int>(cpp.Prime._loadPrime("lime",
		"lime_vk_wait_for_fence", "oiiiiiiiii", false));
	private static var lime_vk_reset_fence = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Bool>(cpp.Prime._loadPrime("lime",
		"lime_vk_reset_fence", "oiiiiiib", false));
	private static var lime_vk_queue_submit = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Bool>(cpp.Prime._loadPrime("lime",
		"lime_vk_queue_submit", "oiiiiiiiiiib", false));
	private static var lime_vk_allocate_memory = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->
		cpp.Object>(cpp.Prime._loadPrime("lime", "lime_vk_allocate_memory", "oiiiiiiiiiio", false));
	private static var lime_vk_free_memory = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->cpp.Void>(cpp.Prime._loadPrime("lime",
		"lime_vk_free_memory", "oiiiiiiv", false));
	private static var lime_vk_upload_memory = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->cpp.Object->Int->Int->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_upload_memory", "oiiiiiiiioiib", false));
	private static var lime_vk_download_memory = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->cpp.Object->Int->Int->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_download_memory", "oiiiiiiiioiib", false));
	private static var lime_vk_map_memory = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_map_memory", "oiiiiiiiiiiib", false));
	private static var lime_vk_unmap_memory = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->cpp.Void>(cpp.Prime._loadPrime("lime",
		"lime_vk_unmap_memory", "oiiiiiiv", false));
	private static var lime_vk_write_mapped_memory = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->cpp.Object->Int->Int->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_write_mapped_memory", "oiiiiiiiioiib", false));
	private static var lime_vk_flush_mapped_memory = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_flush_mapped_memory", "oiiiiiiiiiib", false));
	private static var lime_vk_invalidate_mapped_memory = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_invalidate_mapped_memory", "oiiiiiiiiiib", false));
	private static var lime_vk_create_buffer = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->cpp.Object>(cpp.Prime._loadPrime("lime",
		"lime_vk_create_buffer", "oiiiiiiio", false));
	private static var lime_vk_destroy_buffer = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->cpp.Void>(cpp.Prime._loadPrime("lime",
		"lime_vk_destroy_buffer", "oiiiiiiv", false));
	private static var lime_vk_get_buffer_memory_requirements = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->
		cpp.Object>(cpp.Prime._loadPrime("lime", "lime_vk_get_buffer_memory_requirements", "oiiiiiio", false));
	private static var lime_vk_bind_buffer_memory = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_bind_buffer_memory", "oiiiiiiiiiib", false));
	private static var lime_vk_create_image = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->
		cpp.Object>(cpp.Prime._loadPrime("lime", "lime_vk_create_image", "oiiiiiiiiiiiiiio", false));
	private static var lime_vk_destroy_image = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->cpp.Void>(cpp.Prime._loadPrime("lime",
		"lime_vk_destroy_image", "oiiiiiiv", false));
	private static var lime_vk_get_image_memory_requirements = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->
		cpp.Object>(cpp.Prime._loadPrime("lime", "lime_vk_get_image_memory_requirements", "oiiiiiio", false));
	private static var lime_vk_bind_image_memory = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_bind_image_memory", "oiiiiiiiiiib", false));
	private static var lime_vk_create_swapchain = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->
		cpp.Object>(cpp.Prime._loadPrime("lime", "lime_vk_create_swapchain", "oiiiiiiiiiiiiiio", false));
	private static var lime_vk_destroy_swapchain = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->cpp.Void>(cpp.Prime._loadPrime("lime",
		"lime_vk_destroy_swapchain", "oiiiiiiv", false));
	private static var lime_vk_get_swapchain_images = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->cpp.Object>(cpp.Prime._loadPrime("lime",
		"lime_vk_get_swapchain_images", "oiiiiiio", false));
	private static var lime_vk_acquire_next_image = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->
		cpp.Object>(cpp.Prime._loadPrime("lime", "lime_vk_acquire_next_image", "oiiiiiiiiiiiio", false));
	private static var lime_vk_queue_present = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->
		Int>(cpp.Prime._loadPrime("lime", "lime_vk_queue_present", "oiiiiiiiiiiii", false));
	private static var lime_vk_create_image_view = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->
		cpp.Object>(cpp.Prime._loadPrime("lime", "lime_vk_create_image_view", "oiiiiiiiiio", false));
	private static var lime_vk_destroy_image_view = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->cpp.Void>(cpp.Prime._loadPrime("lime",
		"lime_vk_destroy_image_view", "oiiiiiiv", false));
	private static var lime_vk_create_image_view_ex = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->
		cpp.Object>(cpp.Prime._loadPrime("lime", "lime_vk_create_image_view_ex", "oiiiiiiiiiiiiio", false));
	private static var lime_vk_create_render_pass = new cpp.Callable<cpp.Object->Int->Int->Int->Int->cpp.Object->cpp.Object>(cpp.Prime._loadPrime("lime",
		"lime_vk_create_render_pass", "oiiiioo", false));
	private static var lime_vk_destroy_render_pass = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->cpp.Void>(cpp.Prime._loadPrime("lime",
		"lime_vk_destroy_render_pass", "oiiiiiiv", false));
	private static var lime_vk_create_framebuffer = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->cpp.Object->Int->Int->Int->
		cpp.Object>(cpp.Prime._loadPrime("lime", "lime_vk_create_framebuffer", "oiiiiiioiiio", false));
	private static var lime_vk_destroy_framebuffer = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->cpp.Void>(cpp.Prime._loadPrime("lime",
		"lime_vk_destroy_framebuffer", "oiiiiiiv", false));
	private static var lime_vk_create_shader_module = new cpp.Callable<cpp.Object->Int->Int->Int->Int->cpp.Object->Int->Int->
		cpp.Object>(cpp.Prime._loadPrime("lime", "lime_vk_create_shader_module", "oiiiioiio", false));
	private static var lime_vk_destroy_shader_module = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->cpp.Void>(cpp.Prime._loadPrime("lime",
		"lime_vk_destroy_shader_module", "oiiiiiiv", false));
	private static var lime_vk_create_sampler = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Bool->Float->Int->Float->Float->
		cpp.Object>(cpp.Prime._loadPrime("lime", "lime_vk_create_sampler", "oiiiiiiibdiddo", false));
	private static var lime_vk_destroy_sampler = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->cpp.Void>(cpp.Prime._loadPrime("lime",
		"lime_vk_destroy_sampler", "oiiiiiiv", false));
	private static var lime_vk_create_descriptor_set_layout = new cpp.Callable<cpp.Object->Int->Int->Int->Int->cpp.Object->
		cpp.Object>(cpp.Prime._loadPrime("lime", "lime_vk_create_descriptor_set_layout", "oiiiioo", false));
	private static var lime_vk_destroy_descriptor_set_layout = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->
		cpp.Void>(cpp.Prime._loadPrime("lime", "lime_vk_destroy_descriptor_set_layout", "oiiiiiiv", false));
	private static var lime_vk_create_descriptor_pool = new cpp.Callable<cpp.Object->Int->Int->Int->Int->cpp.Object->cpp.Object>(cpp.Prime._loadPrime("lime",
		"lime_vk_create_descriptor_pool", "oiiiioo", false));
	private static var lime_vk_destroy_descriptor_pool = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->cpp.Void>(cpp.Prime._loadPrime("lime",
		"lime_vk_destroy_descriptor_pool", "oiiiiiiv", false));
	private static var lime_vk_reset_descriptor_pool = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Bool>(cpp.Prime._loadPrime("lime",
		"lime_vk_reset_descriptor_pool", "oiiiiiiib", false));
	private static var lime_vk_allocate_descriptor_set = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->
		cpp.Object>(cpp.Prime._loadPrime("lime", "lime_vk_allocate_descriptor_set", "oiiiiiiiio", false));
	private static var lime_vk_update_descriptor_set_image = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_update_descriptor_set_image", "oiiiiiiiiiiiiib", false));
	private static var lime_vk_update_descriptor_set_buffer = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_update_descriptor_set_buffer", "oiiiiiiiiiiiib", false));
	private static var lime_vk_update_descriptor_sets = new cpp.Callable<cpp.Object->Int->Int->Int->Int->cpp.Object->Bool>(cpp.Prime._loadPrime("lime",
		"lime_vk_update_descriptor_sets", "oiiiiob", false));
	private static var lime_vk_create_pipeline_layout = new cpp.Callable<cpp.Object->Int->Int->Int->Int->cpp.Object->Int->Int->
		cpp.Object>(cpp.Prime._loadPrime("lime", "lime_vk_create_pipeline_layout", "oiiiioiio", false));
	private static var lime_vk_destroy_pipeline_layout = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->cpp.Void>(cpp.Prime._loadPrime("lime",
		"lime_vk_destroy_pipeline_layout", "oiiiiiiv", false));
	private static var lime_vk_create_pipeline_cache = new cpp.Callable<cpp.Object->Int->Int->Int->Int->cpp.Object->Int->Int->
		cpp.Object>(cpp.Prime._loadPrime("lime", "lime_vk_create_pipeline_cache", "oiiiioiio", false));
	private static var lime_vk_destroy_pipeline_cache = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->cpp.Void>(cpp.Prime._loadPrime("lime",
		"lime_vk_destroy_pipeline_cache", "oiiiiiiv", false));
	private static var lime_vk_get_pipeline_cache_data = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->cpp.Object->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_get_pipeline_cache_data", "oiiiiiiob", false));
	private static var lime_vk_create_graphics_pipeline = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->cpp.Object->
		cpp.Object>(cpp.Prime._loadPrime("lime", "lime_vk_create_graphics_pipeline", "oiiiiiiiiiiiioo", false));
	private static var lime_vk_destroy_pipeline = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->cpp.Void>(cpp.Prime._loadPrime("lime",
		"lime_vk_destroy_pipeline", "oiiiiiiv", false));
	private static var lime_vk_queue_submit_synced = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->cpp.Object->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_queue_submit_synced", "oiiiiiiiiob", false));
	private static var lime_vk_cmd_begin_render_pass = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->cpp.Object->cpp.Object->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_cmd_begin_render_pass", "oiiiiiiiiiioob", false));
	private static var lime_vk_cmd_end_render_pass = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Bool>(cpp.Prime._loadPrime("lime",
		"lime_vk_cmd_end_render_pass", "oiiiiiib", false));
	private static var lime_vk_cmd_bind_pipeline = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Bool>(cpp.Prime._loadPrime("lime",
		"lime_vk_cmd_bind_pipeline", "oiiiiiiiiib", false));
	private static var lime_vk_cmd_bind_descriptor_set = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_cmd_bind_descriptor_set", "oiiiiiiiiiiiib", false));
	private static var lime_vk_cmd_bind_descriptor_set_ex = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->cpp.Object->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_cmd_bind_descriptor_set_ex", "oiiiiiiiiiiob", false));
	private static var lime_vk_cmd_bind_descriptor_set_dynamic_offset = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->
		Int->Int->Bool>(cpp.Prime._loadPrime("lime", "lime_vk_cmd_bind_descriptor_set_dynamic_offset", "oiiiiiiiiiiiiib", false));
	private static var lime_vk_cmd_bind_vertex_buffer = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_cmd_bind_vertex_buffer", "oiiiiiiiiiiib", false));
	private static var lime_vk_cmd_bind_index_buffer = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_cmd_bind_index_buffer", "oiiiiiiiiiiib", false));
	private static var lime_vk_cmd_set_viewport = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Float->Float->Float->Float->Float->Float->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_cmd_set_viewport", "oiiiiiiddddddb", false));
	private static var lime_vk_cmd_set_scissor = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_cmd_set_scissor", "oiiiiiiiiiib", false));
	private static var lime_vk_cmd_draw = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Bool>(cpp.Prime._loadPrime("lime",
		"lime_vk_cmd_draw", "oiiiiiiiiiib", false));
	private static var lime_vk_cmd_draw_indexed = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_cmd_draw_indexed", "oiiiiiiiiiiib", false));
	private static var lime_vk_cmd_draw_indirect = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_cmd_draw_indirect", "oiiiiiiiiiiiib", false));
	private static var lime_vk_cmd_draw_indexed_indirect = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_cmd_draw_indexed_indirect", "oiiiiiiiiiiiib", false));
	private static var lime_vk_cmd_copy_buffer = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->cpp.Object->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_cmd_copy_buffer", "oiiiiiiiiiiob", false));
	private static var lime_vk_cmd_copy_buffer_to_image_region = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->cpp.Object->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_cmd_copy_buffer_to_image_region", "oiiiiiiiiiiob", false));
	private static var lime_vk_cmd_copy_image_to_buffer_region = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->cpp.Object->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_cmd_copy_image_to_buffer_region", "oiiiiiiiiiiob", false));
	private static var lime_vk_cmd_pipeline_barrier_image = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->cpp.Object->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_cmd_pipeline_barrier_image", "oiiiiiiiiob", false));
	private static var lime_vk_cmd_clear_color_image = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->cpp.Object->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_cmd_clear_color_image", "oiiiiiiiiiiob", false));
	private static var lime_vk_cmd_clear_depth_stencil_image = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->cpp.Object->cpp.Object->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_cmd_clear_depth_stencil_image", "oiiiiiiiioob", false));
	private static var lime_vk_cmd_clear_attachments = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->cpp.Object->cpp.Object->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_cmd_clear_attachments", "oiiiiiioob", false));
	private static var lime_vk_cmd_blit_image = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->Int->Int->cpp.Object->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_cmd_blit_image", "oiiiiiiiiiiob", false));
	private static var lime_vk_cmd_push_constants = new cpp.Callable<cpp.Object->Int->Int->Int->Int->Int->Int->Int->Int->cpp.Object->cpp.Object->
		Bool>(cpp.Prime._loadPrime("lime", "lime_vk_cmd_push_constants", "oiiiiiiiioob", false));
	private static var lime_vk_get_last_error = new cpp.Callable<Void->cpp.Object>(cpp.Prime._loadPrime("lime", "lime_vk_get_last_error", "o", false));
	private static var lime_vulkan_renderer_create = new cpp.Callable<cpp.Object->String->cpp.Object>(cpp.Prime._loadPrime("lime",
		"lime_vulkan_renderer_create", "oso", false));
	private static var lime_vulkan_renderer_destroy = new cpp.Callable<cpp.Object->cpp.Void>(cpp.Prime._loadPrime("lime", "lime_vulkan_renderer_destroy",
		"ov", false));
	private static var lime_vulkan_renderer_get_info = new cpp.Callable<cpp.Object->cpp.Object>(cpp.Prime._loadPrime("lime", "lime_vulkan_renderer_get_info",
		"oo", false));
	private static var lime_vulkan_renderer_get_last_error = new cpp.Callable<Void->cpp.Object>(cpp.Prime._loadPrime("lime",
		"lime_vulkan_renderer_get_last_error", "o", false));
	private static var lime_vulkan_renderer_set_overlay = new cpp.Callable<cpp.Object->cpp.Object->Int->Int->Int->Int->Bool>(cpp.Prime._loadPrime("lime",
		"lime_vulkan_renderer_set_overlay", "ooiiiib", false));
	private static var lime_vulkan_renderer_clear_overlay = new cpp.Callable<cpp.Object->Bool>(cpp.Prime._loadPrime("lime",
		"lime_vulkan_renderer_clear_overlay", "ob", false));
	private static var lime_vulkan_renderer_render = new cpp.Callable<cpp.Object->Float->Float->Float->Float->Bool>(cpp.Prime._loadPrime("lime",
		"lime_vulkan_renderer_render", "oddddb", false));
	private static var lime_vulkan_renderer_resize = new cpp.Callable<cpp.Object->Bool>(cpp.Prime._loadPrime("lime", "lime_vulkan_renderer_resize", "ob",
		false));
	#else
	@:hlNative("flighthost_vulkan", "hl_window_create_vulkan_surface") private static function lime_window_create_vulkan_surface(handle:lime.system.CFFIPointer, instanceHigh:Int,
			instanceLow:Int):Dynamic
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_window_get_vulkan_drawable_size") private static function lime_window_get_vulkan_drawable_size(handle:lime.system.CFFIPointer):Dynamic
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_window_get_vulkan_instance_extensions") private static function lime_window_get_vulkan_instance_extensions(handle:lime.system.CFFIPointer):hl.NativeArray<hl.Bytes>
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_window_get_vulkan_instance_proc_addr") private static function lime_window_get_vulkan_instance_proc_addr(handle:lime.system.CFFIPointer):Dynamic
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_create_instance") private static function lime_vk_create_instance(handle:lime.system.CFFIPointer, applicationName:String):Dynamic
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_destroy_instance") private static function lime_vk_destroy_instance(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int):Void {}

	@:hlNative("flighthost_vulkan", "hl_vk_destroy_surface") private static function lime_vk_destroy_surface(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
		surfaceHigh:Int, surfaceLow:Int):Void {}

	@:hlNative("flighthost_vulkan", "hl_vk_get_physical_devices") private static function lime_vk_get_physical_devices(handle:lime.system.CFFIPointer, instanceHigh:Int,
			instanceLow:Int, surfaceHigh:Int, surfaceLow:Int):hl.NativeArray<Dynamic>
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_create_device") private static function lime_vk_create_device(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			physicalDeviceHigh:Int, physicalDeviceLow:Int, queueFamilyIndex:Int, extensions:hl.NativeArray<String>, features:Int):Dynamic
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_destroy_device") private static function lime_vk_destroy_device(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
		deviceHigh:Int, deviceLow:Int):Void {}

	@:hlNative("flighthost_vulkan", "hl_vk_device_wait_idle") private static function lime_vk_device_wait_idle(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_queue_wait_idle") private static function lime_vk_queue_wait_idle(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, queueHigh:Int, queueLow:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_create_command_pool") private static function lime_vk_create_command_pool(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, queueFamilyIndex:Int, flags:Int):Dynamic
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_destroy_command_pool") private static function lime_vk_destroy_command_pool(handle:lime.system.CFFIPointer, instanceHigh:Int,
		instanceLow:Int, deviceHigh:Int, deviceLow:Int, commandPoolHigh:Int, commandPoolLow:Int):Void {}

	@:hlNative("flighthost_vulkan", "hl_vk_reset_command_pool") private static function lime_vk_reset_command_pool(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, commandPoolHigh:Int, commandPoolLow:Int, flags:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_allocate_command_buffer") private static function lime_vk_allocate_command_buffer(handle:lime.system.CFFIPointer, instanceHigh:Int,
			instanceLow:Int, deviceHigh:Int, deviceLow:Int, commandPoolHigh:Int, commandPoolLow:Int, level:Int):Dynamic
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_free_command_buffer") private static function lime_vk_free_command_buffer(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
		deviceHigh:Int, deviceLow:Int, commandPoolHigh:Int, commandPoolLow:Int, commandBufferHigh:Int, commandBufferLow:Int):Void {}

	@:hlNative("flighthost_vulkan", "hl_vk_begin_command_buffer") private static function lime_vk_begin_command_buffer(handle:lime.system.CFFIPointer, instanceHigh:Int,
			instanceLow:Int, deviceHigh:Int, deviceLow:Int, commandBufferHigh:Int, commandBufferLow:Int, flags:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_end_command_buffer") private static function lime_vk_end_command_buffer(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, commandBufferHigh:Int, commandBufferLow:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_reset_command_buffer") private static function lime_vk_reset_command_buffer(handle:lime.system.CFFIPointer, instanceHigh:Int,
			instanceLow:Int, deviceHigh:Int, deviceLow:Int, commandBufferHigh:Int, commandBufferLow:Int, flags:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_create_semaphore") private static function lime_vk_create_semaphore(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int):Dynamic
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_destroy_semaphore") private static function lime_vk_destroy_semaphore(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
		deviceHigh:Int, deviceLow:Int, semaphoreHigh:Int, semaphoreLow:Int):Void {}

	@:hlNative("flighthost_vulkan", "hl_vk_create_fence") private static function lime_vk_create_fence(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, flags:Int):Dynamic
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_destroy_fence") private static function lime_vk_destroy_fence(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
		deviceHigh:Int, deviceLow:Int, fenceHigh:Int, fenceLow:Int):Void {}

	@:hlNative("flighthost_vulkan", "hl_vk_wait_for_fence") private static function lime_vk_wait_for_fence(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, fenceHigh:Int, fenceLow:Int, timeoutHigh:Int, timeoutLow:Int):Int
	{
		return 0;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_reset_fence") private static function lime_vk_reset_fence(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int, deviceHigh:Int,
			deviceLow:Int, fenceHigh:Int, fenceLow:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_queue_submit") private static function lime_vk_queue_submit(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, queueHigh:Int, queueLow:Int, commandBufferHigh:Int, commandBufferLow:Int, fenceHigh:Int, fenceLow:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_allocate_memory") private static function lime_vk_allocate_memory(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			physicalDeviceHigh:Int, physicalDeviceLow:Int, deviceHigh:Int, deviceLow:Int, sizeHigh:Int, sizeLow:Int, memoryTypeBits:Int, properties:Int):Dynamic
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_free_memory") private static function lime_vk_free_memory(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int, deviceHigh:Int,
		deviceLow:Int, memoryHigh:Int, memoryLow:Int):Void {}

	@:hlNative("flighthost_vulkan", "hl_vk_upload_memory") private static function lime_vk_upload_memory(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, memoryHigh:Int, memoryLow:Int, offsetHigh:Int, offsetLow:Int, bytes:Bytes, byteOffset:Int, byteLength:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_download_memory") private static function lime_vk_download_memory(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, memoryHigh:Int, memoryLow:Int, offsetHigh:Int, offsetLow:Int, bytes:Bytes, byteOffset:Int, byteLength:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_map_memory") private static function lime_vk_map_memory(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int, deviceHigh:Int,
			deviceLow:Int, memoryHigh:Int, memoryLow:Int, offsetHigh:Int, offsetLow:Int, sizeHigh:Int, sizeLow:Int, flags:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_unmap_memory") private static function lime_vk_unmap_memory(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
		deviceHigh:Int, deviceLow:Int, memoryHigh:Int, memoryLow:Int):Void {}

	@:hlNative("flighthost_vulkan", "hl_vk_write_mapped_memory") private static function lime_vk_write_mapped_memory(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, memoryHigh:Int, memoryLow:Int, offsetHigh:Int, offsetLow:Int, bytes:Bytes, byteOffset:Int, byteLength:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_flush_mapped_memory") private static function lime_vk_flush_mapped_memory(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, memoryHigh:Int, memoryLow:Int, offsetHigh:Int, offsetLow:Int, sizeHigh:Int, sizeLow:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_invalidate_mapped_memory") private static function lime_vk_invalidate_mapped_memory(handle:lime.system.CFFIPointer, instanceHigh:Int,
			instanceLow:Int, deviceHigh:Int, deviceLow:Int, memoryHigh:Int, memoryLow:Int, offsetHigh:Int, offsetLow:Int, sizeHigh:Int, sizeLow:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_create_buffer") private static function lime_vk_create_buffer(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, sizeHigh:Int, sizeLow:Int, usage:Int):Dynamic
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_destroy_buffer") private static function lime_vk_destroy_buffer(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
		deviceHigh:Int, deviceLow:Int, bufferHigh:Int, bufferLow:Int):Void {}

	@:hlNative("flighthost_vulkan", "hl_vk_get_buffer_memory_requirements") private static function lime_vk_get_buffer_memory_requirements(handle:lime.system.CFFIPointer,
			instanceHigh:Int, instanceLow:Int, deviceHigh:Int, deviceLow:Int, bufferHigh:Int, bufferLow:Int):Dynamic
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_bind_buffer_memory") private static function lime_vk_bind_buffer_memory(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, bufferHigh:Int, bufferLow:Int, memoryHigh:Int, memoryLow:Int, offsetHigh:Int, offsetLow:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_create_image") private static function lime_vk_create_image(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, width:Int, height:Int, depth:Int, mipLevels:Int, arrayLayers:Int, format:Int, imageType:Int, tiling:Int, usage:Int,
			samples:Int):Dynamic
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_destroy_image") private static function lime_vk_destroy_image(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
		deviceHigh:Int, deviceLow:Int, imageHigh:Int, imageLow:Int):Void {}

	@:hlNative("flighthost_vulkan", "hl_vk_get_image_memory_requirements") private static function lime_vk_get_image_memory_requirements(handle:lime.system.CFFIPointer,
			instanceHigh:Int, instanceLow:Int, deviceHigh:Int, deviceLow:Int, imageHigh:Int, imageLow:Int):Dynamic
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_bind_image_memory") private static function lime_vk_bind_image_memory(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, imageHigh:Int, imageLow:Int, memoryHigh:Int, memoryLow:Int, offsetHigh:Int, offsetLow:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_create_swapchain") private static function lime_vk_create_swapchain(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			physicalDeviceHigh:Int, physicalDeviceLow:Int, deviceHigh:Int, deviceLow:Int, surfaceHigh:Int, surfaceLow:Int, queueFamilyIndex:Int, width:Int,
			height:Int, presentMode:Int, oldSwapchainHigh:Int, oldSwapchainLow:Int):Dynamic
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_destroy_swapchain") private static function lime_vk_destroy_swapchain(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
		deviceHigh:Int, deviceLow:Int, swapchainHigh:Int, swapchainLow:Int):Void {}

	@:hlNative("flighthost_vulkan", "hl_vk_get_swapchain_images") private static function lime_vk_get_swapchain_images(handle:lime.system.CFFIPointer, instanceHigh:Int,
			instanceLow:Int, deviceHigh:Int, deviceLow:Int, swapchainHigh:Int, swapchainLow:Int):hl.NativeArray<Dynamic>
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_acquire_next_image") private static function lime_vk_acquire_next_image(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, swapchainHigh:Int, swapchainLow:Int, timeoutHigh:Int, timeoutLow:Int, semaphoreHigh:Int, semaphoreLow:Int,
			fenceHigh:Int, fenceLow:Int):Dynamic
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_queue_present") private static function lime_vk_queue_present(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, queueHigh:Int, queueLow:Int, swapchainHigh:Int, swapchainLow:Int, imageIndex:Int, waitSemaphoreHigh:Int,
			waitSemaphoreLow:Int):Int
	{
		return -3;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_create_image_view") private static function lime_vk_create_image_view(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, imageHigh:Int, imageLow:Int, format:Int, aspectMask:Int, viewType:Int):Dynamic
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_destroy_image_view") private static function lime_vk_destroy_image_view(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
		deviceHigh:Int, deviceLow:Int, imageViewHigh:Int, imageViewLow:Int):Void {}

	@:hlNative("flighthost_vulkan", "hl_vk_create_image_view_ex") private static function lime_vk_create_image_view_ex(handle:lime.system.CFFIPointer, instanceHigh:Int,
			instanceLow:Int, deviceHigh:Int, deviceLow:Int, imageHigh:Int, imageLow:Int, format:Int, aspectMask:Int, viewType:Int, baseMipLevel:Int,
			levelCount:Int, baseArrayLayer:Int, layerCount:Int):Dynamic
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_create_render_pass") private static function lime_vk_create_render_pass(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, state:hl.NativeArray<Int>):Dynamic
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_destroy_render_pass") private static function lime_vk_destroy_render_pass(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
		deviceHigh:Int, deviceLow:Int, renderPassHigh:Int, renderPassLow:Int):Void {}

	@:hlNative("flighthost_vulkan", "hl_vk_create_framebuffer") private static function lime_vk_create_framebuffer(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, renderPassHigh:Int, renderPassLow:Int, attachments:hl.NativeArray<Int>, width:Int, height:Int, layers:Int):Dynamic
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_destroy_framebuffer") private static function lime_vk_destroy_framebuffer(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
		deviceHigh:Int, deviceLow:Int, framebufferHigh:Int, framebufferLow:Int):Void {}

	@:hlNative("flighthost_vulkan", "hl_vk_create_shader_module") private static function lime_vk_create_shader_module(handle:lime.system.CFFIPointer, instanceHigh:Int,
			instanceLow:Int, deviceHigh:Int, deviceLow:Int, bytes:Bytes, byteOffset:Int, byteLength:Int):Dynamic
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_destroy_shader_module") private static function lime_vk_destroy_shader_module(handle:lime.system.CFFIPointer, instanceHigh:Int,
		instanceLow:Int, deviceHigh:Int, deviceLow:Int, shaderModuleHigh:Int, shaderModuleLow:Int):Void {}

	@:hlNative("flighthost_vulkan", "hl_vk_create_sampler") private static function lime_vk_create_sampler(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, filter:Int, addressMode:Int, mipmapMode:Int, anisotropyEnable:Bool, maxAnisotropy:Float, compareOp:Int,
			minLod:Float, maxLod:Float):Dynamic
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_destroy_sampler") private static function lime_vk_destroy_sampler(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
		deviceHigh:Int, deviceLow:Int, samplerHigh:Int, samplerLow:Int):Void {}

	@:hlNative("flighthost_vulkan", "hl_vk_create_descriptor_set_layout") private static function lime_vk_create_descriptor_set_layout(handle:lime.system.CFFIPointer,
			instanceHigh:Int, instanceLow:Int, deviceHigh:Int, deviceLow:Int, bindings:hl.NativeArray<Int>):Dynamic
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_destroy_descriptor_set_layout") private static function lime_vk_destroy_descriptor_set_layout(handle:lime.system.CFFIPointer,
		instanceHigh:Int, instanceLow:Int, deviceHigh:Int, deviceLow:Int, layoutHigh:Int, layoutLow:Int):Void {}

	@:hlNative("flighthost_vulkan", "hl_vk_create_descriptor_pool") private static function lime_vk_create_descriptor_pool(handle:lime.system.CFFIPointer, instanceHigh:Int,
			instanceLow:Int, deviceHigh:Int, deviceLow:Int, poolSizes:hl.NativeArray<Int>):Dynamic
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_destroy_descriptor_pool") private static function lime_vk_destroy_descriptor_pool(handle:lime.system.CFFIPointer, instanceHigh:Int,
		instanceLow:Int, deviceHigh:Int, deviceLow:Int, poolHigh:Int, poolLow:Int):Void {}

	@:hlNative("flighthost_vulkan", "hl_vk_reset_descriptor_pool") private static function lime_vk_reset_descriptor_pool(handle:lime.system.CFFIPointer, instanceHigh:Int,
			instanceLow:Int, deviceHigh:Int, deviceLow:Int, poolHigh:Int, poolLow:Int, flags:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_allocate_descriptor_set") private static function lime_vk_allocate_descriptor_set(handle:lime.system.CFFIPointer, instanceHigh:Int,
			instanceLow:Int, deviceHigh:Int, deviceLow:Int, poolHigh:Int, poolLow:Int, layoutHigh:Int, layoutLow:Int):Dynamic
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_update_descriptor_set_image") private static function lime_vk_update_descriptor_set_image(handle:lime.system.CFFIPointer, instanceHigh:Int,
			instanceLow:Int, deviceHigh:Int, deviceLow:Int, setHigh:Int, setLow:Int, binding:Int, descriptorType:Int, imageViewHigh:Int, imageViewLow:Int,
			samplerHigh:Int, samplerLow:Int, imageLayout:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_update_descriptor_set_buffer") private static function lime_vk_update_descriptor_set_buffer(handle:lime.system.CFFIPointer,
			instanceHigh:Int, instanceLow:Int, deviceHigh:Int, deviceLow:Int, setHigh:Int, setLow:Int, binding:Int, descriptorType:Int, bufferHigh:Int,
			bufferLow:Int, offset:Int, range:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_update_descriptor_sets") private static function lime_vk_update_descriptor_sets(handle:lime.system.CFFIPointer, instanceHigh:Int,
			instanceLow:Int, deviceHigh:Int, deviceLow:Int, writes:hl.NativeArray<Int>):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_create_pipeline_layout") private static function lime_vk_create_pipeline_layout(handle:lime.system.CFFIPointer, instanceHigh:Int,
			instanceLow:Int, deviceHigh:Int, deviceLow:Int, setLayouts:hl.NativeArray<Int>, pushConstantStages:Int, pushConstantSize:Int):Dynamic
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_destroy_pipeline_layout") private static function lime_vk_destroy_pipeline_layout(handle:lime.system.CFFIPointer, instanceHigh:Int,
		instanceLow:Int, deviceHigh:Int, deviceLow:Int, layoutHigh:Int, layoutLow:Int):Void {}

	@:hlNative("flighthost_vulkan", "hl_vk_create_pipeline_cache") private static function lime_vk_create_pipeline_cache(handle:lime.system.CFFIPointer, instanceHigh:Int,
			instanceLow:Int, deviceHigh:Int, deviceLow:Int, bytes:Bytes, byteOffset:Int, byteLength:Int):Dynamic
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_destroy_pipeline_cache") private static function lime_vk_destroy_pipeline_cache(handle:lime.system.CFFIPointer, instanceHigh:Int,
		instanceLow:Int, deviceHigh:Int, deviceLow:Int, cacheHigh:Int, cacheLow:Int):Void {}

	@:hlNative("flighthost_vulkan", "hl_vk_get_pipeline_cache_data") private static function lime_vk_get_pipeline_cache_data(handle:lime.system.CFFIPointer, instanceHigh:Int,
			instanceLow:Int, deviceHigh:Int, deviceLow:Int, cacheHigh:Int, cacheLow:Int, bytes:Bytes):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_create_graphics_pipeline") private static function lime_vk_create_graphics_pipeline(handle:lime.system.CFFIPointer, instanceHigh:Int,
			instanceLow:Int, deviceHigh:Int, deviceLow:Int, renderPassHigh:Int, renderPassLow:Int, layoutHigh:Int, layoutLow:Int, vertexShaderHigh:Int,
			vertexShaderLow:Int, fragmentShaderHigh:Int, fragmentShaderLow:Int, state:hl.NativeArray<Int>):Dynamic
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_destroy_pipeline") private static function lime_vk_destroy_pipeline(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
		deviceHigh:Int, deviceLow:Int, pipelineHigh:Int, pipelineLow:Int):Void {}

	@:hlNative("flighthost_vulkan", "hl_vk_queue_submit_synced") private static function lime_vk_queue_submit_synced(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, queueHigh:Int, queueLow:Int, commandBufferHigh:Int, commandBufferLow:Int, state:hl.NativeArray<Int>):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_cmd_begin_render_pass") private static function lime_vk_cmd_begin_render_pass(handle:lime.system.CFFIPointer, instanceHigh:Int,
			instanceLow:Int, deviceHigh:Int, deviceLow:Int, commandBufferHigh:Int, commandBufferLow:Int, renderPassHigh:Int, renderPassLow:Int,
			framebufferHigh:Int, framebufferLow:Int, state:hl.NativeArray<Int>, clear:hl.NativeArray<Float>):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_cmd_end_render_pass") private static function lime_vk_cmd_end_render_pass(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, commandBufferHigh:Int, commandBufferLow:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_cmd_bind_pipeline") private static function lime_vk_cmd_bind_pipeline(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, commandBufferHigh:Int, commandBufferLow:Int, pipelineHigh:Int, pipelineLow:Int, bindPoint:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_cmd_bind_descriptor_set") private static function lime_vk_cmd_bind_descriptor_set(handle:lime.system.CFFIPointer, instanceHigh:Int,
			instanceLow:Int, deviceHigh:Int, deviceLow:Int, commandBufferHigh:Int, commandBufferLow:Int, layoutHigh:Int, layoutLow:Int, setHigh:Int,
			setLow:Int, bindPoint:Int, firstSet:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_cmd_bind_descriptor_set_ex") private static function lime_vk_cmd_bind_descriptor_set_ex(handle:lime.system.CFFIPointer, instanceHigh:Int,
			instanceLow:Int, deviceHigh:Int, deviceLow:Int, commandBufferHigh:Int, commandBufferLow:Int, layoutHigh:Int, layoutLow:Int, setHigh:Int,
			setLow:Int, state:hl.NativeArray<Int>):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_cmd_bind_descriptor_set_dynamic_offset") private static function lime_vk_cmd_bind_descriptor_set_dynamic_offset(handle:lime.system.CFFIPointer,
		instanceHigh:Int, instanceLow:Int, deviceHigh:Int, deviceLow:Int, commandBufferHigh:Int, commandBufferLow:Int, layoutHigh:Int,
			layoutLow:Int, setHigh:Int, setLow:Int, dynamicOffset:Int, firstSet:Int, bindPoint:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_cmd_bind_vertex_buffer") private static function lime_vk_cmd_bind_vertex_buffer(handle:lime.system.CFFIPointer, instanceHigh:Int,
			instanceLow:Int, deviceHigh:Int, deviceLow:Int, commandBufferHigh:Int, commandBufferLow:Int, bufferHigh:Int, bufferLow:Int, binding:Int,
			offsetHigh:Int, offsetLow:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_cmd_bind_index_buffer") private static function lime_vk_cmd_bind_index_buffer(handle:lime.system.CFFIPointer, instanceHigh:Int,
			instanceLow:Int, deviceHigh:Int, deviceLow:Int, commandBufferHigh:Int, commandBufferLow:Int, bufferHigh:Int, bufferLow:Int, offsetHigh:Int,
			offsetLow:Int, indexType:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_cmd_set_viewport") private static function lime_vk_cmd_set_viewport(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, commandBufferHigh:Int, commandBufferLow:Int, x:Float, y:Float, width:Float, height:Float, minDepth:Float,
			maxDepth:Float):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_cmd_set_scissor") private static function lime_vk_cmd_set_scissor(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, commandBufferHigh:Int, commandBufferLow:Int, x:Int, y:Int, width:Int, height:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_cmd_draw") private static function lime_vk_cmd_draw(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int, deviceHigh:Int,
			deviceLow:Int, commandBufferHigh:Int, commandBufferLow:Int, vertexCount:Int, instanceCount:Int, firstVertex:Int, firstInstance:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_cmd_draw_indexed") private static function lime_vk_cmd_draw_indexed(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, commandBufferHigh:Int, commandBufferLow:Int, indexCount:Int, instanceCount:Int, firstIndex:Int, vertexOffset:Int,
			firstInstance:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_cmd_draw_indirect") private static function lime_vk_cmd_draw_indirect(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, commandBufferHigh:Int, commandBufferLow:Int, bufferHigh:Int, bufferLow:Int, offsetHigh:Int, offsetLow:Int,
			drawCount:Int, stride:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_cmd_draw_indexed_indirect") private static function lime_vk_cmd_draw_indexed_indirect(handle:lime.system.CFFIPointer, instanceHigh:Int,
			instanceLow:Int, deviceHigh:Int, deviceLow:Int, commandBufferHigh:Int, commandBufferLow:Int, bufferHigh:Int, bufferLow:Int, offsetHigh:Int,
			offsetLow:Int, drawCount:Int, stride:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_cmd_copy_buffer") private static function lime_vk_cmd_copy_buffer(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, commandBufferHigh:Int, commandBufferLow:Int, sourceHigh:Int, sourceLow:Int, destinationHigh:Int,
			destinationLow:Int, state:hl.NativeArray<Int>):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_cmd_copy_buffer_to_image_region") private static function lime_vk_cmd_copy_buffer_to_image_region(handle:lime.system.CFFIPointer,
			instanceHigh:Int, instanceLow:Int, deviceHigh:Int, deviceLow:Int, commandBufferHigh:Int, commandBufferLow:Int, bufferHigh:Int, bufferLow:Int,
			imageHigh:Int, imageLow:Int, state:hl.NativeArray<Int>):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_cmd_copy_image_to_buffer_region") private static function lime_vk_cmd_copy_image_to_buffer_region(handle:lime.system.CFFIPointer,
			instanceHigh:Int, instanceLow:Int, deviceHigh:Int, deviceLow:Int, commandBufferHigh:Int, commandBufferLow:Int, imageHigh:Int, imageLow:Int,
			bufferHigh:Int, bufferLow:Int, state:hl.NativeArray<Int>):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_cmd_pipeline_barrier_image") private static function lime_vk_cmd_pipeline_barrier_image(handle:lime.system.CFFIPointer, instanceHigh:Int,
			instanceLow:Int, deviceHigh:Int, deviceLow:Int, commandBufferHigh:Int, commandBufferLow:Int, imageHigh:Int, imageLow:Int,
			state:hl.NativeArray<Int>):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_cmd_clear_color_image") private static function lime_vk_cmd_clear_color_image(handle:lime.system.CFFIPointer, instanceHigh:Int,
			instanceLow:Int, deviceHigh:Int, deviceLow:Int, commandBufferHigh:Int, commandBufferLow:Int, imageHigh:Int, imageLow:Int, layout:Int,
			aspectMask:Int, clear:hl.NativeArray<Float>):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_cmd_clear_depth_stencil_image") private static function lime_vk_cmd_clear_depth_stencil_image(handle:lime.system.CFFIPointer,
			instanceHigh:Int, instanceLow:Int, deviceHigh:Int, deviceLow:Int, commandBufferHigh:Int, commandBufferLow:Int, imageHigh:Int, imageLow:Int,
			state:hl.NativeArray<Int>, clear:hl.NativeArray<Float>):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_cmd_clear_attachments") private static function lime_vk_cmd_clear_attachments(handle:lime.system.CFFIPointer, instanceHigh:Int,
			instanceLow:Int, deviceHigh:Int, deviceLow:Int, commandBufferHigh:Int, commandBufferLow:Int, state:hl.NativeArray<Int>,
			clear:hl.NativeArray<Float>):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_cmd_blit_image") private static function lime_vk_cmd_blit_image(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, commandBufferHigh:Int, commandBufferLow:Int, sourceHigh:Int, sourceLow:Int, destinationHigh:Int,
			destinationLow:Int, state:hl.NativeArray<Int>):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_cmd_push_constants") private static function lime_vk_cmd_push_constants(handle:lime.system.CFFIPointer, instanceHigh:Int, instanceLow:Int,
			deviceHigh:Int, deviceLow:Int, commandBufferHigh:Int, commandBufferLow:Int, layoutHigh:Int, layoutLow:Int, state:hl.NativeArray<Int>,
			bytes:Bytes):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vk_get_last_error") private static function lime_vk_get_last_error():hl.Bytes
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vulkan_renderer_create") private static function lime_vulkan_renderer_create(handle:lime.system.CFFIPointer, applicationName:String):lime.system.CFFIPointer
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vulkan_renderer_destroy") private static function lime_vulkan_renderer_destroy(handle:lime.system.CFFIPointer):Void {}

	@:hlNative("flighthost_vulkan", "hl_vulkan_renderer_get_info") private static function lime_vulkan_renderer_get_info(handle:lime.system.CFFIPointer):hl.Bytes
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vulkan_renderer_get_last_error") private static function lime_vulkan_renderer_get_last_error():hl.Bytes
	{
		return null;
	}

	@:hlNative("flighthost_vulkan", "hl_vulkan_renderer_set_overlay") private static function lime_vulkan_renderer_set_overlay(handle:lime.system.CFFIPointer, bytes:Bytes, width:Int,
			height:Int, x:Int, y:Int):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vulkan_renderer_clear_overlay") private static function lime_vulkan_renderer_clear_overlay(handle:lime.system.CFFIPointer):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vulkan_renderer_render") private static function lime_vulkan_renderer_render(handle:lime.system.CFFIPointer, red:Float, green:Float,
			blue:Float, alpha:Float):Bool
	{
		return false;
	}

	@:hlNative("flighthost_vulkan", "hl_vulkan_renderer_resize") private static function lime_vulkan_renderer_resize(handle:lime.system.CFFIPointer):Bool
	{
		return false;
	}

	#end
	#elseif (lime >= "8.4.0-rc.1")
	/*
		Lime 8.4's Vulkan calls that its classes make outside the lime_vulkan guard, where lime-flight does not build
		Vulkan: they answer as stock's natives do when Lime is built without lime-vulkan, and a window is never a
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
		lime._internal.flight.WebViews.processEvents();
	}
	#end

	/** Whether SDL made the window whose backend handle is given transparent **/
	public static function lime_window_get_transparent(handle:Dynamic):Bool
	{
		final window = Std.downcast(handle, Window);
		final desktop = window == null ? null : Std.downcast(window.host.operations.identity, lime._internal.flight.DesktopWindow);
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

	private static function desktopWindow(windowID:Int):lime._internal.flight.DesktopWindow
	{
		final application = lime.app.Application.current;
		final window = application == null ? null : @:privateAccess application.__windowByID.get(windowID);
		return window == null ? null : Std.downcast(window.host.operations.identity, lime._internal.flight.DesktopWindow);
	}
	#end

	#if (lime >= "8.4.0-rc.1")
	/**
		The clipboard's text as Lime's binding gives it, or null without any: the suite's ClipboardFormatTest reads it
		through the binding on HashLink, to see that what each read copies is collected.
	**/
	public static function lime_clipboard_get_text():#if hl hl.Bytes #else String #end
	{
		final text = lime._internal.flight.ClipboardText.read();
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
			case 6: lime._internal.flight.SystemPaths.cacheDirectory(null, company, file);
			case 1: lime._internal.flight.SystemPaths.applicationStorageDirectory(["company" => company, "file" => file]);
			case 2: lime._internal.flight.SystemPaths.specialDirectory("Desktop");
			case 3: lime._internal.flight.SystemPaths.specialDirectory("Documents");
			case 5: lime._internal.flight.SystemPaths.specialDirectory();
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
		final face = Std.downcast(src, lime._internal.flight.CairoImageContext.NativeFreeTypeFont);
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
		return lime._internal.flight.SecureStore.clear(id);
	}

	// Fills bytes with the value and gives it back, or gives null where key has none, as Lime's binding does
	public static function lime_secure_storage_get(id:String, directory:String, key:String, bytes:haxe.io.Bytes):haxe.io.Bytes
	{
		final value = lime._internal.flight.SecureStore.get(id, key);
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
		if (__secureStorageSupported == null) __secureStorageSupported = lime._internal.flight.SecureStore.isSupported();
		return __secureStorageSupported;
	}

	public static function lime_secure_storage_remove(id:String, directory:String, key:String):Bool
	{
		return lime._internal.flight.SecureStore.remove(id, key);
	}

	public static function lime_secure_storage_set(id:String, directory:String, key:String, bytes:haxe.io.Bytes):Bool
	{
		return lime._internal.flight.SecureStore.set(id, key, bytes);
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
		return lime._internal.flight.SystemFiles.secureRandom(buffer, offset, length);
	}

	// Lime 8.4's location. lime-flight builds Linux, which stock gives no location (GeolocationStub: denied, not
	// supported, and a start that cannot begin). What a platform reports waits in a queue for the application's loop,
	// as in stock's Geolocation.cpp, and is dispatched through the handler registered here on its next pass. Here only
	// Lime's suite fills it, through the test hook.

	private static inline var GEOLOCATION_MAX_QUEUED = 64;

	private static var geolocationCallback:Void->Void = null;
	private static var geolocationEventObject:Dynamic = null;
	private static var geolocationQueue:Array<{type:Int, code:Int, values:Array<Float>}> = [];
	private static var geolocationDispatching = false;

	public static function lime_geolocation_event_manager_register(callback:Void->Void, eventObject:Dynamic):Void
	{
		geolocationCallback = callback;
		geolocationEventObject = eventObject;
	}

	public static function lime_geolocation_get_permission_status():Int
	{
		return 2;
	}

	public static function lime_geolocation_is_supported():Bool
	{
		return false;
	}

	public static function lime_geolocation_request_permission():Void {}

	public static function lime_geolocation_start(accuracy:Int, interval:Int):Bool
	{
		return false;
	}

	public static function lime_geolocation_stop():Void {}

	/**
		Queues an error (type 0, with its code) or a location (type 1, with its eight values as text separated by
		spaces: latitude, longitude, altitude, horizontal and vertical accuracy, speed, heading and time), as stock's
		test hook does. Returns false for another type or a location without eight numbers.
	**/
	public static function lime_geolocation_test_push_event(type:Int, code:Int, values:String):Bool
	{
		var numbers:Array<Float> = [];
		switch (type)
		{
			case 0:
			case 1:
				final parts = values == null ? [] : ~/\s+/g.split(StringTools.trim(values));
				for (i in 0...8)
				{
					final value = i < parts.length ? parseGeolocationNumber(parts[i]) : null;
					if (value == null) return false;
					numbers.push(value);
				}
			default:
				return false;
		}
		if (geolocationQueue.length >= GEOLOCATION_MAX_QUEUED) geolocationQueue.shift();
		geolocationQueue.push({type: type, code: code, values: numbers});
		NativeApplication.__updateGeolocation = updateGeolocation;
		// As stock's wake handler ends the loop's wait
		final application = lime.app.Application.current;
		if (application != null) @:privateAccess application.__backend.requestDelivery();
		return true;
	}

	// Called by the application's loop on each pass. A listener that runs the loop again leaves the rest for later
	private static function updateGeolocation():Void
	{
		if (geolocationDispatching || geolocationCallback == null || geolocationQueue.length == 0) return;
		final events = geolocationQueue;
		geolocationQueue = [];
		geolocationDispatching = true;
		try
		{
			for (event in events)
			{
				// The whole event is copied over the registered object, as HashLink copies the native one
				final info:Dynamic = geolocationEventObject;
				final values = event.type == 1 ? event.values : [for (i in 0...8) 0.0];
				info.type = event.type;
				info.code = event.code;
				info.latitude = values[0];
				info.longitude = values[1];
				info.altitude = values[2];
				info.horizontalAccuracy = values[3];
				info.verticalAccuracy = values[4];
				info.speed = values[5];
				info.heading = values[6];
				info.timestamp = values[7];
				geolocationCallback();
			}
		}
		catch (exception:Dynamic)
		{
			geolocationDispatching = false;
			throw exception;
		}
		geolocationDispatching = false;
	}

	// As strtod reads a number: decimal or exponent forms, and nan and infinity with an optional sign
	private static function parseGeolocationNumber(text:String):Null<Float>
	{
		final lower = text.toLowerCase();
		final sign = StringTools.startsWith(lower, "-") ? -1.0 : 1.0;
		final unsigned = StringTools.startsWith(lower, "-") || StringTools.startsWith(lower, "+") ? lower.substr(1) : lower;
		if (unsigned == "nan") return Math.NaN;
		if (unsigned == "inf" || unsigned == "infinity") return sign * Math.POSITIVE_INFINITY;
		if (!~/^[+-]?([0-9]+\.?[0-9]*|\.[0-9]+)(e[+-]?[0-9]+)?$/.match(lower)) return null;
		return Std.parseFloat(text);
	}
	#end
}
#else
/** Lime's classes import this on every target, as stock's NativeCFFI exists on every target **/
@:noCompletion class NativeCFFI {}
#end
