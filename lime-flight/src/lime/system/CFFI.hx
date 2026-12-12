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
#end

#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
class CFFI
{
	public static var available:Bool = #if lime_cffi true #else false #end;
	public static var enabled:Bool = #if (lime_cffi && !disable_cffi) true #else false #end;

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
		if (enabled && library != "lime")
		{
			if (library == null || method == null) return null;
			#if optional_cffi
			lazy = true;
			#end
			if (lazy) return NativeLibrary.loadLazy(library, method, args);
			#if !(iphone || android || webassembly || static_link || tvos)
			if (!haxe.io.Path.isAbsolute(library))
			{
				final local = haxe.io.Path.join([haxe.io.Path.directory(Sys.programPath()), library]);
				try
				{
					final primitive = NativeLibrary.load(local, method, args);
					if (primitive != null) return primitive;
				}
				catch (_:Dynamic) {}
			}
			#end
			try return NativeLibrary.load(library, method, args) catch (_:Dynamic) return null;
		}
		#end
		return Reflect.makeVarArgs(function(_) return {});
	}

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
