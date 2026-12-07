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
	public var version:Int;

	public function new()
	{
		#if (macro || commonjs || lime_disable_assets_version)
		version = 0;
		#else
		version = cacheVersion();
		#end
	}

	public function exists(id:String, ?type:AssetType):Bool
	{
		return switch (type)
		{
			case IMAGE: image.exists(id);
			case FONT: font.exists(id);
			case SOUND, MUSIC: audio.exists(id);
			case null: image.exists(id) || font.exists(id) || audio.exists(id);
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
		}
		else
		{
			clearPrefix(audio, prefix);
			clearPrefix(font, prefix);
			clearPrefix(image, prefix);
		}
	}

	private static function clearPrefix<T>(cache:Map<String, T>, prefix:String):Void
	{
		for (key in cache.keys())
		{
			if (StringTools.startsWith(key, prefix)) cache.remove(key);
		}
	}

	private static macro function cacheVersion():haxe.macro.Expr.ExprOf<Int>
	{
		final version = haxe.macro.Context.definedValue("lime-assets-version");
		return macro $v{version == null ? Std.int(Math.random() * 1000000) : Std.parseInt(version)};
	}
}
