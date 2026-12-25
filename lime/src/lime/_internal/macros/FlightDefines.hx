package lime._internal.macros;

#if macro
import haxe.io.Path;
import haxe.macro.Compiler;
import haxe.macro.Context;
import sys.FileSystem;

/** Reproduces the target defines from Lime 8.3.2 for projects using this package. **/
class FlightDefines
{
	public static function configure():Void
	{
		for (directory in Context.getClassPath())
		{
			final original = Path.join([directory, "lime", "_internal", "macros", "DefineMacro.hx"]);
			if (FileSystem.exists(original))
				Context.fatalError('Real Lime shares the classpath with lime-flight: $directory', Context.currentPos());
		}

		// The shared host layer is the flighthost haxelib, a dependency in haxelib.json.
		if (!Context.defined("tools") && !Context.defined("flash")
			&& !Lambda.exists(Context.getClassPath(), directory -> FileSystem.exists(Path.join([directory, "flighthost", "NativeBindingBuild.hx"]))))
			Context.fatalError("lime-flight needs the flighthost library: haxelib dev flighthost <checkout>/host", Context.currentPos());
		Compiler.define("lime-flight");
		// OpenAL Soft's capture, only for an application that captures. Lime's tools define tools for the
		// application's build too, so this comes first
		if ((Context.defined("hl") || Context.defined("cpp")) && !Context.defined("nocffi")) CaptureMacro.register();
		if (Context.defined("tools") || Context.defined("flash")) return;

		if (Context.defined("js"))
		{
			if (!Context.defined("nodejs"))
			{
				for (define in ["html5", "web", "lime-canvas", "lime-dom", "lime-howlerjs", "lime-webgl"])
					Compiler.define(define);
			}
			return;
		}

		Compiler.define("native");
		// HashLink's fmt library, which stock Lime ships beside its bundled HashLink
		if (Context.defined("hl")) flighthost.HashLinkFormat.configure();
		if (Context.defined("flight") && (Context.defined("hl") || Context.defined("cpp")))
		{
			for (directory in Context.getClassPath())
			{
				final header = Path.join([directory, "../native/include/openfl_compression.h"]);
				if (!FileSystem.exists(header)) continue;
				Compiler.define("openfl_flight_desktop_compression");
				if (sys.io.File.getContent(header).indexOf("openfl_compression_decode_lime_zlib(") != -1)
					Compiler.define("openfl_flight_desktop_lime_zlib");
				break;
			}
		}
		final cffi = !Context.defined("nocffi") && !Context.defined("eval");
		if (Context.defined("ios") || Context.defined("android") || Context.defined("tizen"))
		{
			Compiler.define("mobile");
			if (cffi) Compiler.define("lime-opengles");
		}
		else if (Context.defined("webassembly") || Context.defined("wasm") || Context.defined("emscripten"))
		{
			for (define in ["webassembly", "wasm", "emscripten", "web"]) Compiler.define(define);
			if (cffi) Compiler.define("lime-opengles");
		}
		else
		{
			Compiler.define("desktop");
			if (cffi) Compiler.define("lime-opengl");
		}

		if (cffi)
		{
			// As FlightPlatform sets them for builds through the tools: the native libraries lime-flight vendors, and
			// lime-vorbis where the Flight package builds desktop audio (its VorbisFile binding is part of it).
			// lime-openal stays undefined (review ruling, 2026-12-22)
			for (define in ["lime-cffi", "lime-cairo", "lime-curl", "lime-harfbuzz"])
				Compiler.define(define);
			if (Context.defined("flight") && (Context.defined("hl") || Context.defined("cpp"))
				&& Lambda.exists(Context.getClassPath(), directory -> FileSystem.exists(Path.join([directory, "../native/include/openfl_desktop_audio.h"]))))
				Compiler.define("lime-vorbis");
		}
		else
		{
			Compiler.define("disable-cffi");
		}
	}
}
#end
