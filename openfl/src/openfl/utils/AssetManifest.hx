package openfl.utils;

import haxe.io.Bytes;
#if (!lime_flight && lime)
import lime.utils.AssetManifest as LimeAssetManifest;
#else
import lime._internal.flight.AssetManifestCodec.parse as parseManifest;
import lime._internal.flight.AssetManifestCodec.resolveFile as resolveManifestFile;
import lime._internal.flight.AssetManifestCodec.serialize as serializeManifest;
#end

#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
class AssetManifest #if (!lime_flight && lime) extends LimeAssetManifest #end
{
	#if !(!lime_flight && lime)
	public var assets:Array<Dynamic>;
	public var libraryArgs:Array<String>;
	public var libraryType:String;
	public var name:String;
	public var rootPath:String;
	public var version:Int;
	#end

	public function new()
	{
		#if (!lime_flight && lime)
		super();
		#else
		assets = [];
		libraryArgs = [];
		version = 2;
		#end
	}

	public function addBitmapData(path:String, id:String = null):Void
	{
		assets.push({
			path: path,
			id: (id != null ? id : path),
			type: AssetType.IMAGE,
			preload: true
		});
	}

	public function addBytes(path:String, id:String = null):Void
	{
		assets.push({
			path: path,
			id: (id != null ? id : path),
			type: AssetType.BINARY,
			preload: true
		});
	}

	public function addFont(name:String, id:String = null):Void
	{
		assets.push({
			path: name,
			id: (id != null ? id : name),
			type: AssetType.FONT,
			preload: true
		});
	}

	public function addSound(paths:Array<String>, id:String = null):Void
	{
		assets.push({
			pathGroup: paths,
			id: (id != null ? id : paths[0]),
			type: AssetType.SOUND,
			preload: true
		});
	}

	public function addText(path:String, id:String = null):Void
	{
		assets.push({
			path: path,
			id: (id != null ? id : path),
			type: AssetType.TEXT,
			preload: true
		});
	}

	public static function fromBytes(bytes:Bytes, rootPath:String = null):AssetManifest
	{
		#if (!lime_flight && lime)
		var manifest = LimeAssetManifest.fromBytes(bytes, rootPath);
		return __fromLimeManifest(manifest);
		#else
		return bytes == null ? null : parse(bytes.getString(0, bytes.length), rootPath);
		#end
	}

	public static function fromFile(path:String, rootPath:String = null):AssetManifest
	{
		#if (!lime_flight && lime)
		var manifest = LimeAssetManifest.fromFile(path, rootPath);
		return __fromLimeManifest(manifest);
		#else
		if (path == null) return null;
		var file = __resolveFile(path, rootPath);
		return fromBytes(ByteArray.fromFile(file.path), file.rootPath);
		#end
	}

	public static function loadFromBytes(bytes:Bytes, rootPath:String = null):Future<AssetManifest>
	{
		#if (!lime_flight && lime)
		return LimeAssetManifest.loadFromBytes(bytes, rootPath).then(function(manifest)
		{
			return Future.withValue(__fromLimeManifest(manifest));
		});
		#else
		return Future.withValue(fromBytes(bytes, rootPath));
		#end
	}

	public static function loadFromFile(path:String, rootPath:String = null):Future<AssetManifest>
	{
		#if (!lime_flight && lime)
		return LimeAssetManifest.loadFromFile(path, rootPath).then(function(manifest)
		{
			return Future.withValue(__fromLimeManifest(manifest));
		});
		#else
		if (path == null) return null;
		var file = __resolveFile(path, rootPath);
		return ByteArray.loadFromFile(file.path).then(function(bytes)
		{
			try
			{
				return Future.withValue(fromBytes(bytes, file.rootPath));
			}
			catch (error:Dynamic)
			{
				return cast Future.withError(error);
			}
		});
		#end
	}

	public static function parse(data:String, rootPath:String = null):AssetManifest
	{
		#if (!lime_flight && lime)
		var manifest = LimeAssetManifest.parse(data, rootPath);
		return __fromLimeManifest(manifest);
		#else
		return parseManifest(data, rootPath, () -> new AssetManifest());
		#end
	}

	#if (!lime_flight && lime)
	@:noCompletion private static function __fromLimeManifest(limeManifest:LimeAssetManifest):AssetManifest
	{
		var manifest:AssetManifest = null;
		if (limeManifest != null)
		{
			manifest = new AssetManifest();
			manifest.assets = limeManifest.assets;
			manifest.libraryArgs = limeManifest.libraryArgs;
			manifest.libraryType = limeManifest.libraryType;
			manifest.name = limeManifest.name;
			manifest.rootPath = limeManifest.rootPath;
			manifest.version = limeManifest.version;
		}
		return manifest;
	}
	#else
	public function serialize():String
	{
		return serializeManifest(this);
	}

	@:noCompletion private static function __resolveFile(path:String, rootPath:String):{path:String, rootPath:String}
	{
		return resolveManifestFile(path, rootPath);
	}
	#end
}
