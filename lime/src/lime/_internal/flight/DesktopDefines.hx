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

		// Every overlay is part of lime-flight's own Flight build, so its define is constant on desktop; openfl-flight's
		// and lime-flight's code no longer branch on them (they fold into openfl_flight_native_host), and they stay
		// defined for code outside this repo that checks them. A package missing a header is out of date.
		for (feature in ["audio", "audio_samples", "bitmap", "dialog", "display", "filters", "gamepad", "graphics", "input",
			"keyboard", "scene", "stage3d_wgpu", "text", "text_canvas", "tiles", "video", "window"])
			requireHeader(root, 'openfl_desktop_${feature}.h', rebuild);
		requireHeader(root, "openfl_compression.h", rebuild);
		for (feature in ["font_vertical_metrics", "audio", "audio_suspend", "audio_samples", "audio_direct_filter", "audio_aux_echo",
			"audio_filtered_sends", "bitmap_version", "display_modes", "display_orientation", "screen_timeout", "video", "video_info",
			"compression", "lime_zlib", "checked_raw_deflate", "locale", "dialog", "filters", "input", "gamepad", "keyboard", "scene",
			"text", "text_canvas", "window", "tiles", "graphics", "joystick", "gamepad_service", "gamepad_control", "graphics_raster",
			"keyboard_text_input", "scale9_explain", "graphics_frame", "graphics_render_paths", "text_raster", "text_raster_monochrome",
			"clipboard_watch", "clipboard_formats", "screens", "window_controls", "window_icon", "window_mouse_lock", "window_drops",
			"window_notifications", "window_capture", "window_native_handles", "window_without_renderer", "event_wait",
			"winit_event_wait", "context_loss", "text_input_rect", "render_events", "cached_render_events", "render_shaders"])
			Compiler.define('openfl_flight_desktop_${feature}');
		// Native processes are a platform difference: the process host (openfl/native/process) is POSIX (posix_spawn, pipes),
		// so Windows has none yet
		if (Sys.systemName() != "Windows") Compiler.define("openfl_flight_desktop_process");
		// Stage filter passes run as Flight custom shader effects; the dev define openfl_flight_desktop_filters_runner keeps
		// the runner's own passes, to test that patch path on its own
		if (!Context.defined("openfl_flight_desktop_filters_runner")) Compiler.define("openfl_flight_desktop_filter_effects");
		configureStage3D();
	}

	static function requireHeader(root:String, name:String, rebuild:String):Void
	{
		final header = Path.join([root, "native/include", name]);
		if (!sys.FileSystem.exists(header))
			Context.fatalError('lime-flight\'s Flight package is missing ${header}: it is out of date. Run ${rebuild}.', Context.currentPos());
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

	public static function configureStage3D():Void
	{
		Compiler.define("openfl_flight_desktop_stage3d_wgpu");
		for (feature in ["composition", "target", "program", "glsl", "buffers", "draw", "texture_levels", "state", "batch", "frame_batch"])
		{
			// openfl_flight_stage3d_wgpu_stock (dev) runs Stage3D on Flight's stock WGPU path, without the overlay's GLSL and batches
			if (Context.defined("openfl_flight_stage3d_wgpu_stock") && ["glsl", "batch", "frame_batch"].contains(feature)) continue;
			Compiler.define('openfl_flight_desktop_stage3d_wgpu_${feature}');
		}
	}
}
#end
