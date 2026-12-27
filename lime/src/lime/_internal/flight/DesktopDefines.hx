package lime._internal.flight;

#if macro
import haxe.io.Path;
import haxe.macro.Compiler;
import haxe.macro.Context;

/**
	Defines every desktop capability the extracted Flight package provides (`openfl_flight_desktop_*`), from its
	headers. This is the one detector: openfl-flight (`ExtraParamsMacro.configureFlightDesktop`, which the haxelib and
	`lime/tools/flight/build-flight-app.mjs` call) and lime-flight's builds of stock OpenFL or Lime alone (the `lime`
	frontend of `build-flight-app.mjs`) both use it.
**/
class DesktopDefines
{
	public static function configure():Void
	{
		Compiler.define("openfl_flight_native_host");
		final packageFile = Context.resolvePath("flight_hx/Package.hx");
		final flightRoot = Path.directory(Path.directory(Path.directory(packageFile)));
		// From flight-hx 0.8.0 the registered flight haxelib (the flight-hx clone) supplies the externs and
		// flight_ffi.h, and -Dflight_native=<dir> names lime-flight's composed package with the binaries, the
		// overlay headers and the provenance that records its patches. A flight haxelib registered to the package
		// itself still works: then both are the same directory.
		final nativeDefine = Context.definedValue("flight_native");
		final root = nativeDefine == null || nativeDefine == "" || nativeDefine == "1" ? flightRoot
			: Path.normalize(sys.FileSystem.absolutePath(nativeDefine));
		if (Context.defined("cpp") && root != flightRoot) addOverlayIncludes(Path.join([root, "native/include"]));
		final rebuild = "lime rebuild " + (switch (Sys.systemName()) { case "Mac": "mac"; case "Windows": "windows"; default: "linux"; });
		final provenancePath = Path.join([root, "generated/externs/provenance.json"]);
		if (!sys.FileSystem.exists(provenancePath))
			Context.fatalError('${root} is not a Flight package. Remove -Dflight_native to use the one lime builds, or run ${rebuild}.', Context.currentPos());
		final provenance:Dynamic = haxe.Json.parse(sys.io.File.getContent(provenancePath));
		final patches:Array<Dynamic> = provenance.source.patches;
		final patchNames = [for (patch in patches) patch.path];
		// lime-flight runs only on its own Flight build (Flight, its two patches and the native overlays): a standard
		// Flight binary has neither the patches nor the overlays
		if (!patchNames.contains("patches/flight/openfl-desktop.patch"))
			Context.fatalError('${root} is a standard Flight package. lime-flight runs only on its own Flight build, never the standard Flight '
				+ 'binary: remove -Dflight_native to use the one lime builds, or run ${rebuild}.', Context.currentPos());
		// The bindings come from the registered flight-hx and the binary from lime's package: both must come from the same
		// Flight source and flight-hx patches, or the bindings do not match the library
		if (root != flightRoot)
		{
			final bindings:Dynamic = haxe.Json.parse(sys.io.File.getContent(Path.join([flightRoot, "generated/externs/provenance.json"])));
			final bindingPatches:Array<Dynamic> = bindings.source.patches;
			final matches = bindings.source.commit == provenance.source.commit
				&& Lambda.foreach(bindingPatches, binding -> Lambda.exists(patches, patch -> patch.path == binding.path && patch.sha256 == binding.sha256));
			if (!matches)
				Context.fatalError('The registered flight haxelib (${flightRoot}) is for Flight ${bindings.source.commit}, but lime-flight\'s '
					+ 'Flight package (${root}) was built from Flight ${provenance.source.commit} with other flight-hx patches. Check out '
					+ 'the flight-hx commit lime/tools/flight/flight-pin.mjs names in that clone, then run ${rebuild}.', Context.currentPos());
		}

		final flightHeader = Path.join([root, "native/include/flight_ffi.h"]);
		final flightApi = sys.FileSystem.exists(flightHeader) ? sys.io.File.getContent(flightHeader) : "";
		if (sys.FileSystem.exists(Path.join([root, "native/include/openfl_desktop_text.h"])) && flightApi.indexOf("flight_get_font_metrics(") != -1)
			Compiler.define("openfl_flight_desktop_font_vertical_metrics");
		final audioHeader = Path.join([root, "native/include/openfl_desktop_audio.h"]);
		if (sys.FileSystem.exists(audioHeader))
		{
			Compiler.define("openfl_flight_desktop_audio");
			if (sys.io.File.getContent(audioHeader).indexOf("openfl_desktop_audio_set_suspended(") != -1)
				Compiler.define("openfl_flight_desktop_audio_suspend");
		}
		final samplesHeader = Path.join([root, "native/include/openfl_desktop_audio_samples.h"]);
		if (sys.FileSystem.exists(samplesHeader))
		{
			Compiler.define("openfl_flight_desktop_audio_samples");
			final samplesApi = sys.io.File.getContent(samplesHeader);
			if (samplesApi.indexOf("openfl_desktop_audio_samples_set_direct_filter(") != -1)
				Compiler.define("openfl_flight_desktop_audio_direct_filter");
			if (samplesApi.indexOf("openfl_desktop_audio_aux_configure_echo(") != -1)
				Compiler.define("openfl_flight_desktop_audio_aux_echo");
			if (samplesApi.indexOf("openfl_desktop_audio_samples_set_auxiliary_send(") != -1)
				Compiler.define("openfl_flight_desktop_audio_filtered_sends");
		}
		final bitmapHeader = Path.join([root, "native/include/openfl_desktop_bitmap.h"]);
		if (sys.FileSystem.exists(bitmapHeader))
		{
			final bitmapApi = sys.io.File.getContent(bitmapHeader);
			if (bitmapApi.indexOf("openfl_desktop_bitmap_version(") != -1)
				Compiler.define("openfl_flight_desktop_bitmap_version");
		}
		final displayHeader = Path.join([root, "native/include/openfl_desktop_display.h"]);
		if (sys.FileSystem.exists(displayHeader))
		{
			Compiler.define("openfl_flight_desktop_display_modes");
			final displayApi = sys.io.File.getContent(displayHeader);
			if (displayApi.indexOf("openfl_desktop_display_watch_orientation(") != -1)
				Compiler.define("openfl_flight_desktop_display_orientation");
			if (displayApi.indexOf("openfl_desktop_display_get_screen_timeout(") != -1)
				Compiler.define("openfl_flight_desktop_screen_timeout");
		}
		final videoHeader = Path.join([root, "native/include/openfl_desktop_video.h"]);
		if (sys.FileSystem.exists(videoHeader))
		{
			Compiler.define("openfl_flight_desktop_video");
			if (sys.io.File.getContent(videoHeader).indexOf("openfl_desktop_video_playback_info(") != -1)
				Compiler.define("openfl_flight_desktop_video_info");
		}
		configureStage3D(root);
		final compressionHeader = Path.join([root, "native/include/openfl_compression.h"]);
		if (sys.FileSystem.exists(compressionHeader))
		{
			Compiler.define("openfl_flight_desktop_compression");
			final compressionApi = sys.io.File.getContent(compressionHeader);
			if (compressionApi.indexOf("openfl_compression_decode_lime_zlib(") != -1)
				Compiler.define("openfl_flight_desktop_lime_zlib");
			if (compressionApi.indexOf("openfl_compression_decode_raw_deflate(") != -1)
				Compiler.define("openfl_flight_desktop_checked_raw_deflate");
		}
		if (flightApi.indexOf("flight_get_sdl_service_user_folder(") != -1)
			Compiler.define("openfl_flight_desktop_locale");
		if (Sys.systemName() != "Windows" && flightApi.indexOf("flight_spawn_native_shell_process(") != -1)
			Compiler.define("openfl_flight_desktop_process");
		for (feature in ["dialog", "filters", "input", "gamepad", "keyboard", "scene", "text", "text_canvas", "window", "tiles", "graphics"])
		{
			final header = Path.join([root, 'native/include/openfl_desktop_${feature}.h']);
			if (!sys.FileSystem.exists(header))
				Context.fatalError('lime-flight\'s Flight package is missing ${header}: it is out of date. Run ${rebuild}.', Context.currentPos());
			Compiler.define('openfl_flight_desktop_${feature}');
			if (feature == "gamepad")
			{
				final gamepadApi = sys.io.File.getContent(header);
				if (gamepadApi.indexOf("openfl_read_desktop_joystick(") != -1)
					Compiler.define("openfl_flight_desktop_joystick");
				if (gamepadApi.indexOf("openfl_attach_desktop_gamepad(FlightSdlServiceHost") != -1)
					Compiler.define("openfl_flight_desktop_gamepad_service");
				if (gamepadApi.indexOf("openfl_desktop_gamepad_control(") != -1)
					Compiler.define("openfl_flight_desktop_gamepad_control");
			}
			// Stage filter passes run as Flight custom shader effects (GL; WGPU opts in with
			// openfl_flight_desktop_filter_effects_wgpu). openfl_flight_desktop_filters_runner keeps the runner's own passes.
			if (feature == "filters" && !Context.defined("openfl_flight_desktop_filters_runner")
				&& sys.io.File.getContent(header).indexOf("openfl_desktop_filters_effect(") != -1)
				Compiler.define("openfl_flight_desktop_filter_effects");
			if (feature == "graphics" && sys.io.File.getContent(header).indexOf("openfl_desktop_graphics_rasterize(") != -1)
				Compiler.define("openfl_flight_desktop_graphics_raster");
			if (feature == "keyboard" && sys.io.File.getContent(header).indexOf("openfl_desktop_keyboard_set_text_input(") != -1)
				Compiler.define("openfl_flight_desktop_keyboard_text_input");
			if (feature == "graphics" && sys.io.File.getContent(header).indexOf("openfl_desktop_graphics_explain_scale9(") != -1)
				Compiler.define("openfl_flight_desktop_scale9_explain");
			if (feature == "tiles")
			{
				final abi = sys.io.File.getContent(header);
				if (abi.indexOf("openfl_desktop_graphics_begin_frame(") != -1) Compiler.define("openfl_flight_desktop_graphics_frame");
				if (abi.indexOf("openfl_desktop_graphics_render_paths(") != -1) Compiler.define("openfl_flight_desktop_graphics_render_paths");
			}
			if (feature == "text_canvas")
			{
				final abi = sys.io.File.getContent(header);
				if (abi.indexOf("openfl_desktop_text_canvas_rasterize(") != -1) Compiler.define("openfl_flight_desktop_text_raster");
				if (abi.indexOf("openfl_desktop_text_canvas_rasterize_monochrome(") != -1) Compiler.define("openfl_flight_desktop_text_raster_monochrome");
			}
			if (feature == "text")
			{
				final abi = sys.io.File.getContent(header);
				if (abi.indexOf("openfl_desktop_clipboard_watch(") != -1) Compiler.define("openfl_flight_desktop_clipboard_watch");
				if (abi.indexOf("openfl_desktop_clipboard_set_items(") != -1) Compiler.define("openfl_flight_desktop_clipboard_formats");
			}
			if (feature == "window")
			{
				final abi = sys.io.File.getContent(header);
				if (abi.indexOf("openfl_desktop_window_screens(") != -1) Compiler.define("openfl_flight_desktop_screens");
				if (abi.indexOf("openfl_desktop_window_text_input_area(") != -1) Compiler.define("openfl_flight_desktop_window_controls");
				if (abi.indexOf("openfl_desktop_window_set_icon(") != -1) Compiler.define("openfl_flight_desktop_window_icon");
				if (abi.indexOf("openfl_desktop_window_set_mouse_lock(") != -1) Compiler.define("openfl_flight_desktop_window_mouse_lock");
				if (abi.indexOf("openfl_desktop_window_take_drop(") != -1) Compiler.define("openfl_flight_desktop_window_drops");
				else if (abi.indexOf("openfl_desktop_window_take_drop_file(") != -1) Compiler.define("openfl_flight_desktop_window_drop_files");
				if (abi.indexOf("openfl_desktop_window_take_notification(") != -1) Compiler.define("openfl_flight_desktop_window_notifications");
				if (abi.indexOf("openfl_desktop_window_read_presentation_pixels(") != -1) Compiler.define("openfl_flight_desktop_window_capture");
				if (abi.indexOf("openfl_desktop_window_native_handles(") != -1) Compiler.define("openfl_flight_desktop_window_native_handles");
				if (abi.indexOf("openfl_desktop_window_request_sdl_without_renderer(") != -1
					&& abi.indexOf("openfl_desktop_create_winit_host_without_surface(") != -1)
					Compiler.define("openfl_flight_desktop_window_without_renderer");
				if (abi.indexOf("openfl_desktop_wait_events(") != -1 && abi.indexOf("openfl_desktop_wake_events(") != -1)
					Compiler.define("openfl_flight_desktop_event_wait");
				if (abi.indexOf("openfl_desktop_wait_winit_host(") != -1) Compiler.define("openfl_flight_desktop_winit_event_wait");
			}
			if (feature == "window" && sys.io.File.getContent(header).indexOf("openfl_desktop_window_poll_context_loss(") != -1)
				Compiler.define("openfl_flight_desktop_context_loss");
			if (feature == "window" && sys.io.File.getContent(header).indexOf("openfl_desktop_window_text_input_rect(") != -1)
				Compiler.define("openfl_flight_desktop_text_input_rect");
			if (feature == "scene")
			{
				final abi = sys.io.File.getContent(header);
				if (abi.indexOf("openfl_desktop_render_event_draw(") != -1) Compiler.define("openfl_flight_desktop_render_events");
				if (abi.indexOf("openfl_desktop_render_event_draw_cached(") != -1) Compiler.define("openfl_flight_desktop_cached_render_events");
				if (abi.indexOf("openfl_desktop_render_shader_program(") != -1) Compiler.define("openfl_flight_desktop_render_shaders");
			}
		}
	}

	/** hxcpp sees flight-hx's include directory; the overlay headers are in the composed package's. **/
	static function addOverlayIncludes(include:String):Void
	{
		final xml = '<files id="haxe"><compilerflag value="-I${StringTools.htmlEscape(include, true)}" /></files>';
		Context.onGenerate(types ->
		{
			for (type in types)
				switch (type)
				{
					case TInst(reference, _) if (!reference.get().isExtern && !reference.get().isInterface):
						reference.get().meta.add(":buildXml", [macro $v{xml}], Context.currentPos());
						return;
					default:
				}
		});
	}

	public static function configureStage3D(root:String):Void
	{
		final header = Path.join([root, "native/include/openfl_desktop_stage3d_wgpu.h"]);
		if (!sys.FileSystem.exists(header)) return;
		final api = sys.io.File.getContent(header);
		Compiler.define("openfl_flight_desktop_stage3d_wgpu");
		for (feature in [
			{name: "composition", symbol: "layer_composite"},
			{name: "target", symbol: "layer_read_region"},
			{name: "program", symbol: "program_create"},
			{name: "glsl", symbol: "program_create_glsl"},
			{name: "buffers", symbol: "buffer_create"},
			{name: "draw", symbol: "draw_submit"},
			{name: "texture_levels", symbol: "texture_upload_level"},
			{name: "state", symbol: "layer_create_configured"},
			{name: "batch", symbol: "batch_create"},
			{name: "frame_batch", symbol: "batch_prepend"}
		])
		{
			if (Context.defined("openfl_flight_stage3d_wgpu_stock") && ["glsl", "batch", "frame_batch"].contains(feature.name)) continue;
			if (api.indexOf('openfl_desktop_stage3d_wgpu_${feature.symbol}(') != -1)
				Compiler.define('openfl_flight_desktop_stage3d_wgpu_${feature.name}');
		}
	}
}
#end
