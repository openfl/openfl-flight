package openfl.utils;

import haxe.io.Bytes;
#if (!lime_flight && lime)
import lime.utils.AssetManifest as LimeAssetManifest;
#else
import haxe.io.Path;
import haxe.Json;
import haxe.Serializer;
import haxe.Unserializer;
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
		#elseif macro
		return null;
		#else
		if (data == null || data == "") return null;
		var source:Dynamic = Json.parse(data);
		var manifest = new AssetManifest();
		if (Reflect.hasField(source, "name")) manifest.name = source.name;
		if (Reflect.hasField(source, "libraryType")) manifest.libraryType = source.libraryType;
		if (Reflect.hasField(source, "rootPath")) manifest.rootPath = source.rootPath;
		if (Reflect.hasField(source, "libraryArgs")) manifest.libraryArgs = source.libraryArgs;
		if (Reflect.hasField(source, "assets"))
		{
			manifest.assets = Reflect.hasField(source, "version") && source.version <= 2 ? Unserializer.run(source.assets) : source.assets;
		}
		if (rootPath != null && rootPath != "")
		{
			manifest.rootPath = manifest.rootPath == null || manifest.rootPath == "" ? rootPath : rootPath + "/" + manifest.rootPath;
		}
		return manifest;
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
		#if macro
		return null;
		#else
		return Json.stringify({
			version: version,
			libraryType: libraryType,
			libraryArgs: libraryArgs,
			name: name,
			assets: Serializer.run(assets),
			rootPath: rootPath
		});
		#end
	}

	@:noCompletion private static function __resolveFile(path:String, rootPath:String):{path:String, rootPath:String}
	{
		var queryIndex = path.indexOf("?");
		var basePath = queryIndex < 0 ? path : path.substr(0, queryIndex);
		basePath = StringTools.replace(basePath, "\\", "/");
		while (basePath.length > 1 && StringTools.endsWith(basePath, "/")) basePath = basePath.substr(0, basePath.length - 1);
		var bundle = StringTools.endsWith(basePath, ".bundle");
		if (rootPath == null) rootPath = bundle || basePath == "/" ? basePath : Path.directory(basePath);
		if (bundle) path = basePath + "/library.json" + (queryIndex < 0 ? "" : path.substr(queryIndex));
		return {path: path, rootPath: rootPath};
	}
	#end
}
