package lime.system;

#if (!lime_doc_gen || lime_cffi)
#if macro
import lime._internal.macros.CFFIMacro;
#end
#if (lime_cffi && !disable_cffi && !macro)
#if cpp
import cpp.Lib as NativeLibrary;
#elseif neko
import neko.Lib as NativeLibrary;
#end
#if (cpp || neko)
import haxe.io.Path;
import sys.io.Process;
#end
#end

#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
class CFFI
{
	public static var available:Bool = #if lime_cffi true #else false #end;
	public static var enabled:Bool = #if (lime_cffi && !disable_cffi) true #else false #end;

	#if (lime_cffi && !disable_cffi && !macro && (cpp || neko))
	private static final modulePaths = new Map<String, String>();
	#end

	#if macro
	public static function build(defaultLibrary:String = "lime")
	{
		return CFFIMacro.build(defaultLibrary);
	}
	#end

	/**
		Tries to load a native CFFI primitive on compatible platforms.
		@param library The name of the extension library.
		@param method The exported primitive method name.
		@param args The number of arguments.
		@param lazy Whether to defer a missing-symbol error until the primitive is called.
	**/
	public static function load(library:String, method:String, args:Int = 0, lazy:Bool = false):Dynamic
	{
		#if (lime_cffi && !disable_cffi && !macro && (cpp || neko))
		if (enabled)
		{
			if (library == null || method == null) return null;
			#if optional_cffi
			lazy = true;
			#end
			final cached = modulePaths.get(library);
			if (library == "lime")
			{
				// The Flight application has no stock Lime NDLL to load.
				modulePaths.set(library, library);
				final message = 'Lime NDLL primitive "$method" is unavailable in Flight.';
				if (lazy) return Reflect.makeVarArgs(function(_) throw new haxe.Exception(message));
				#if cpp
				throw new haxe.Exception(message);
				#else
				if (cached != null) throw new haxe.Exception(message);
				return null;
				#end
			}
			if (lazy)
			{
				modulePaths.set(library, library);
				return NativeLibrary.loadLazy(library, method, args);
			}
			#if (cpp && (iphone || android || webassembly || static_link || tvos))
			return NativeLibrary.load(library, method, args);
			#else
			// Lime uses the direct loader on subsequent lookups, preserving its errors.
			if (cached != null) return NativeLibrary.load(cached, method, args);
			modulePaths.set(library, library);
			var primitive:Dynamic = null;
			final absolute = Path.isAbsolute(library);
			if (!absolute)
			{
				final local = Path.directory(Sys.programPath()) + "/";
				primitive = tryLoad(local + library, library, method, args);
				if (primitive != null) return primitive;
			}
			primitive = tryLoad(library, library, method, args);
			if (primitive != null) return primitive;

			final ndllFolder = findNDLLFolder();
			if (ndllFolder == "") return null;
			#if cpp
			var platform:String;
			try
			{
				final platformName = NativeLibrary.load("std", "sys_string", 0);
				platform = platformName();
			}
			catch (error:Dynamic)
			{
				throw new haxe.Exception('Could not resolve CFFI primitive "$library@$method" through the Lime NDLL directory: $error');
			}
			#else
			final platform = Sys.systemName();
			#end
			if (absolute) return null;
			for (suffix in ["", "64", "Arm64"])
			{
				primitive = tryLoad(ndllFolder + platform + suffix + "/" + library, library, method, args);
				if (primitive != null) return primitive;
			}
			return null;
			#end
		}
		#end
		return Reflect.makeVarArgs(function(_) return {});
	}

	#if (lime_cffi && !disable_cffi && !macro && (cpp || neko))
	private static function tryLoad(path:String, library:String, method:String, args:Int):Dynamic
	{
		try
		{
			final primitive = NativeLibrary.load(path, method, args);
			if (primitive != null) modulePaths.set(library, path);
			return primitive;
		}
		catch (_:Dynamic)
		{
			return null;
		}
	}

	private static function findNDLLFolder():String
	{
		final process = try new Process("haxelib", ["path", "lime"]) catch (_:Dynamic) return "";
		try
		{
			while (true)
			{
				final line = StringTools.trim(process.stdout.readLine());
				if (StringTools.startsWith(line, "-L "))
				{
					process.close();
					return Path.addTrailingSlash(line.substr(3));
				}
			}
		}
		catch (_:haxe.io.Eof) {}
		process.close();
		return "";
	}
	#end

	public static macro function loadPrime(library:String, method:String, signature:String, lazy:Bool = false):Dynamic
	{
		final count = signature.length - 1;
		final args = count > 5 ? -1 : count;
		return macro {call: lime.system.CFFI.load($v{library}, $v{method}, $v{args}, $v{lazy})};
	}

	@:dox(hide) #if !hl inline #end public static function stringValue(#if hl value:hl.Bytes #else value:String #end):String
	{
		#if hl
		return value != null ? @:privateAccess String.fromUTF8(value) : null;
		#else
		return value;
		#end
	}
}
#end
