package flighthost;

import haxe.io.Path;
#if !macro
import haxe.Json;
import haxe.Serializer;
import haxe.Unserializer;
#end

private typedef ManifestFields =
{
	var assets:Array<Dynamic>;
	var libraryArgs:Array<String>;
	var libraryType:String;
	var name:String;
	var rootPath:String;
	var version:Int;
}

/** Reads the Lime asset manifest format for both facades. **/
@:noCompletion
class AssetManifestCodec
{
	public static extern inline function parse<T:ManifestFields>(data:String, rootPath:String, create:Void->T):T
	{
		#if macro
		return null;
		#else
		return if (data == null || data == "")
		{
			null;
		}
		else
		{
			final source:Dynamic = Json.parse(data);
			final manifest = create();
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
			manifest;
		};
		#end
	}

	public static extern inline function serialize(manifest:ManifestFields):String
	{
		#if macro
		return null;
		#else
		return Json.stringify({
			version: manifest.version,
			libraryType: manifest.libraryType,
			libraryArgs: manifest.libraryArgs,
			name: manifest.name,
			assets: Serializer.run(manifest.assets),
			rootPath: manifest.rootPath
		});
		#end
	}

	public static extern inline function resolveFile(path:String, rootPath:String):{path:String, rootPath:String}
	{
		final queryIndex = path.indexOf("?");
		var basePath = StringTools.replace(queryIndex < 0 ? path : path.substr(0, queryIndex), "\\", "/");
		while (basePath.length > 1 && StringTools.endsWith(basePath, "/")) basePath = basePath.substr(0, basePath.length - 1);
		final bundle = StringTools.endsWith(basePath, ".bundle");
		return {
			path: bundle ? basePath + "/library.json" + (queryIndex < 0 ? "" : path.substr(queryIndex)) : path,
			rootPath: rootPath != null ? rootPath : bundle || basePath == "/" ? basePath : Path.directory(basePath)
		};
	}
}
