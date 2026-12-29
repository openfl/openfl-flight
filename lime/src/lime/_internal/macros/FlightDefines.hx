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

		Compiler.define("lime-flight");
		// OpenAL Soft's capture, only for an application that captures. Lime's tools define tools for the
		// application's build too, so this comes first
		if ((Context.defined("hl") || Context.defined("cpp")) && !Context.defined("nocffi")) CaptureMacro.register();
		// A build through lime's tools (FlightPlatform) has the platform's defines already, as stock Lime's include.xml
		// gives them; it sets lime-native or lime-html5 beside tools. Any other build, tools defined or not, gets them here
		if ((Context.defined("tools") && (Context.defined("lime-native") || Context.defined("lime-html5"))) || Context.defined("flash")) return;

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
		if (Context.defined("hl")) lime._internal.flight.HashLinkFormat.configure();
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
			// lime-vorbis on native targets, where lime-flight's Flight build always has desktop audio (its VorbisFile
			// binding is part of it). lime-openal stays undefined (review ruling, 2026-12-22)
			for (define in ["lime-cffi", "lime-cairo", "lime-curl", "lime-harfbuzz"])
				Compiler.define(define);
			if (Context.defined("flight") && (Context.defined("hl") || Context.defined("cpp")))
				Compiler.define("lime-vorbis");
			// lime-openalsoft, as stock's include.xml defines it on desktop (see FlightPlatform), and lime-openal stays out
			if (Context.defined("desktop") && !Context.defined("static_link") && !Context.defined("lime-mojoal")
				&& !Context.defined("winrt"))
				Compiler.define("lime-openalsoft");
		}
		else
		{
			Compiler.define("disable-cffi");
		}
	}
}
#end
