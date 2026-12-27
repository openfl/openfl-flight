package lime.utils;

import lime._internal.flight.AssetManifestCodec.parse as parseManifest;
import lime._internal.flight.AssetManifestCodec.resolveFile as resolveManifestFile;
import lime._internal.flight.AssetManifestCodec.serialize as serializeManifest;
import lime.app.Future;

#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
class AssetManifest
{
	public var assets:Array<Dynamic>;
	public var libraryArgs:Array<String>;
	public var libraryType:String;
	public var name:String;
	public var rootPath:String;
	public var version:Int;

	public function new()
	{
		assets = [];
		libraryArgs = [];
		version = 2;
	}

	public static function fromBytes(bytes:Bytes, rootPath:String = null):AssetManifest
	{
		return bytes == null ? null : parse(bytes.getString(0, bytes.length), rootPath);
	}

	public static function fromFile(path:String, rootPath:String = null):AssetManifest
	{
		if (path == null) return null;
		final file = __resolveFile(path, rootPath);
		return fromBytes(Bytes.fromFile(file.path), file.rootPath);
	}

	public static function loadFromBytes(bytes:Bytes, rootPath:String = null):Future<AssetManifest>
	{
		return Future.withValue(fromBytes(bytes, rootPath));
	}

	public static function loadFromFile(path:String, rootPath:String = null):Future<AssetManifest>
	{
		if (path == null) return null;
		final file = __resolveFile(path, rootPath);
		return Bytes.loadFromFile(file.path).then(bytes -> {
			try
			{
				return Future.withValue(fromBytes(bytes, file.rootPath));
			}
			catch (error:Dynamic)
			{
				return cast Future.withError(error);
			}
		});
	}

	public static function parse(data:String, rootPath:String = null):AssetManifest
	{
		return parseManifest(data, rootPath, () -> new AssetManifest());
	}

	public function serialize():String
	{
		return serializeManifest(this);
	}

	private static function __resolveFile(path:String, rootPath:String):{path:String, rootPath:String}
	{
		return resolveManifestFile(path, rootPath);
	}

	/** Lime 8.4's root path for a manifest at `path`, which `Assets.loadLibrary` uses as stock's does **/
	private static function __resolveRootPath(rootPath:String, path:String):String
	{
		if (rootPath != null) return rootPath;

		var queryIndex = path.indexOf("?");
		rootPath = queryIndex > -1 ? path.substr(0, queryIndex) : path;
		rootPath = StringTools.replace(rootPath, "\\", "/");

		while (StringTools.endsWith(rootPath, "/"))
		{
			if (rootPath == "/") return rootPath;
			rootPath = rootPath.substr(0, rootPath.length - 1);
		}

		return StringTools.endsWith(rootPath, ".bundle") ? rootPath : haxe.io.Path.directory(rootPath);
	}
}
