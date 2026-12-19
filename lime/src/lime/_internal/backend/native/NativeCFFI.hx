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
class NativeCFFI
{
	/** Makes the OpenGL context of the window whose backend handle is given current, as Lime's binding does **/
	public static function lime_window_context_make_current(handle:Dynamic):Void
	{
		final window = Std.downcast(handle, Window);
		if (window == null || window.context == null || window.context.gl == null) return;
		(window.context.gl : NativeGLCommands).makeCurrent();
	}

	#if (lime >= "8.4.0-rc.1")
	/**
		The directory of `type` (Lime's SystemDirectory) for `company` and `file`, as Lime's binding: the suite's
		CacheDirectoryTest reads the cache directory through it after changing XDG_CACHE_HOME, which System, keeping
		the path it read first, would not see. The cache directory (6) and application storage (1) are given.
	**/
	public static function lime_system_get_directory(type:Int, company:String, file:String):#if hl hl.Bytes #else String #end
	{
		final path = switch (type)
		{
			case 6: flighthost.SystemPaths.cacheDirectory(null, company, file);
			case 1: flighthost.SystemPaths.applicationStorageDirectory(["company" => company, "file" => file]);
			default: null;
		}
		#if hl
		return path == null ? null : @:privateAccess path.toUtf8();
		#else
		return path;
		#end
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
