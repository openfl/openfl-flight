package lime.utils;

import lime.graphics.Image;
import lime.media.AudioBuffer;

#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
class AssetCache
{
	public var audio:Map<String, AudioBuffer> = new Map();
	public var enabled:Bool = true;
	public var image:Map<String, Image> = new Map();
	public var font:Map<String, Dynamic> = new Map();
	#if (lime >= "8.4.0-rc.1")
	public var bytes:Map<String, Bytes> = new Map();
	public var text:Map<String, String> = new Map();
	#end
	public var version:Int;

	public function new()
	{
		#if (macro || commonjs || lime_disable_assets_version)
		version = 0;
		#else
		version = lime._internal.macros.AssetCacheMacro.version();
		#end
	}

	public function exists(id:String, ?type:AssetType):Bool
	{
		return switch (type)
		{
			case IMAGE: image.exists(id);
			case FONT: font.exists(id);
			case SOUND, MUSIC: audio.exists(id);
			#if (lime >= "8.4.0-rc.1")
			case BINARY: bytes.exists(id);
			case TEXT: text.exists(id);
			#end
			case null: image.exists(id) || font.exists(id) || audio.exists(id)
				#if (lime >= "8.4.0-rc.1") || bytes.exists(id) || text.exists(id) #end;
			default: false;
		};
	}

	public function set(id:String, type:AssetType, asset:Dynamic):Void
	{
		switch (type)
		{
			case FONT:
				font.set(id, asset);
			case IMAGE:
				if (!(asset is Image)) throw "Cannot cache non-Image asset: " + asset + " as Image";
				image.set(id, asset);
			case SOUND, MUSIC:
				if (!(asset is AudioBuffer)) throw "Cannot cache non-AudioBuffer asset: " + asset + " as AudioBuffer";
				audio.set(id, asset);
			#if (lime >= "8.4.0-rc.1")
			case BINARY:
				if (!(asset is haxe.io.Bytes)) throw "Cannot cache non-Bytes asset: " + asset + " as Bytes";
				bytes.set(id, asset);
			case TEXT:
				if (!(asset is String)) throw "Cannot cache non-String asset: " + asset + " as String";
				text.set(id, asset);
			#end
			default:
				throw type + " assets are not cachable";
		}
	}

	public function clear(prefix:String = null):Void
	{
		if (prefix == null)
		{
			audio = new Map();
			font = new Map();
			image = new Map();
			#if (lime >= "8.4.0-rc.1")
			bytes = new Map();
			text = new Map();
			#end
		}
		else
		{
			clearPrefix(audio, prefix);
			clearPrefix(font, prefix);
			clearPrefix(image, prefix);
			#if (lime >= "8.4.0-rc.1")
			clearPrefix(bytes, prefix);
			clearPrefix(text, prefix);
			#end
		}
	}

	private static function clearPrefix<T>(cache:Map<String, T>, prefix:String):Void
	{
		for (key in cache.keys())
		{
			if (StringTools.startsWith(key, prefix)) cache.remove(key);
		}
	}
}
