package lime.utils;

import haxe.io.Bytes;
import haxe.io.BytesInput;
import haxe.io.Input;
import haxe.zip.InflateImpl;
import haxe.zip.Reader;
import lime.app.Future;
import lime.utils.Bytes as LimeBytes;

#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
class AssetBundle
{
	public var data:Map<String, Bytes>;
	public var paths:Array<String>;

	public function new()
	{
		data = new Map();
		paths = [];
	}

	public static function fromBytes(bytes:Bytes):AssetBundle
	{
		#if (lime >= "8.4.0-rc.1")
		try
		{
			return __extractBundle(new BytesInput(bytes));
		}
		catch (_:Dynamic)
		{
			return null;
		}
		#else
		return __extractBundle(new BytesInput(bytes));
		#end
	}

	public static function fromFile(path:String):AssetBundle
	{
		#if sys
		#if (lime >= "8.4.0-rc.1")
		try
		{
			return fromBytes(sys.io.File.getBytes(path));
		}
		catch (_:Dynamic)
		{
			return null;
		}
		#else
		return fromBytes(sys.io.File.getBytes(path));
		#end
		#else
		return null;
		#end
	}

	public static function loadFromBytes(bytes:Bytes):Future<AssetBundle>
	{
		#if (lime >= "8.4.0-rc.1")
		try
		{
			return Future.withValue(__extractBundle(new BytesInput(bytes)));
		}
		catch (error:Dynamic)
		{
			return cast Future.withError("Not a zip file: " + Std.string(error));
		}
		#else
		return Future.withValue(fromBytes(bytes));
		#end
	}

	public static function loadFromFile(path:String):Future<AssetBundle>
	{
		return LimeBytes.loadFromFile(path).then(bytes -> {
			try
			{
				return loadFromBytes(bytes);
			}
			catch (error:Dynamic)
			{
				return cast Future.withError(error);
			}
		});
	}

	@:noCompletion private static function __extractBundle(input:Input):AssetBundle
	{
		final bundle = new AssetBundle();
		for (entry in Reader.readZip(input))
		{
			var data = entry.data;
			if (entry.compressed)
			{
				final compressed = new BytesInput(data);
				final inflater = new InflateImpl(compressed, false, false);
				data = Bytes.alloc(entry.fileSize);
				if (inflater.readBytes(data, 0, data.length) != data.length || inflater.readBytes(Bytes.alloc(1), 0, 1) != 0)
					throw 'Invalid compressed data for ${entry.fileName}';
				#if sys
				// Lime's native decoder returns null for empty deflated entries.
				if (data.length == 0) data = null;
				#end
			}
			bundle.data.set(entry.fileName, data);
			bundle.paths.push(entry.fileName);
		}
		return bundle;
	}
}
