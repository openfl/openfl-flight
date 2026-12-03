package openfl.utils;

import openfl.display.MovieClip;
#if (js && flight_esm)
import openfl.display.BitmapData;
#if !lime
import openfl.utils._internal.FlightSWFLiteLibrary;
#end
import openfl.media.Sound;
import openfl.text.Font;
#end
#if lime
import lime.graphics.Image;
import lime.media.AudioBuffer;
import lime.text.Font;
import lime.utils.AssetLibrary as LimeAssetLibrary;
import lime.utils.AssetManifest;
import lime.utils.Bytes;
#end

#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
class AssetLibrary #if lime extends LimeAssetLibrary #end
{
	#if lime
	@:noCompletion private var __proxy:LimeAssetLibrary;
	#end

	#if (js && flight_esm)
	private var __basePath:String;
	#if !lime
	private var __swfDataPath:String;
	private var __swf:FlightSWFLiteLibrary;
	#end
	private var __assets:Map<String, Dynamic> = [];
	private var __loaded:Map<String, Dynamic> = [];
	#end

	public function new()
	{
		#if lime
		super();
		#end
	}

	public function bind(className:String, instance:Dynamic = null):Bool
	{
		return false;
	}

	#if lime
	public override function exists(id:String, type:String):Bool
	{
		if (__proxy != null)
		{
			return __proxy.exists(id, type);
		}
		else
		{
			return super.exists(id, type);
		}
	}
	#else
	public function exists(id:String, type:String):Bool
	{
		#if (js && flight_esm)
		if (__hasMovieClip(id, type)) return true;
		var asset = __assets.get(id);
		return asset != null && (type == null || asset.type == type);
		#else
		return false;
		#end
	}
	#end

	public static function fromBundle(bundle:AssetBundle):AssetLibrary
	{
		#if lime
		var library = LimeAssetLibrary.fromBundle(bundle);

		if (library != null)
		{
			if ((library is AssetLibrary))
			{
				return cast library;
			}
			else
			{
				var _library = new AssetLibrary();
				_library.__proxy = library;
				return _library;
			}
		}
		else
		{
			return null;
		}
		#else
		return null;
		#end
	}

	public static function fromBytes(bytes:ByteArray, rootPath:String = null):AssetLibrary
	{
		#if lime
		return cast fromManifest(AssetManifest.fromBytes(bytes, rootPath));
		#else
		return null;
		#end
	}

	public static function fromFile(path:String, rootPath:String = null):AssetLibrary
	{
		#if lime
		return cast fromManifest(AssetManifest.fromFile(path, rootPath));
		#else
		return null;
		#end
	}

	public static function fromManifest(manifest:AssetManifest):#if (java && lime) LimeAssetLibrary #else AssetLibrary #end
	{
		#if lime
		var library = LimeAssetLibrary.fromManifest(manifest);

		if (library != null)
		{
			if ((library is AssetLibrary))
			{
				return cast library;
			}
			else
			{
				var _library = new AssetLibrary();
				_library.__proxy = library;
				return _library;
			}
		}
		else
		{
			return null;
		}
		#elseif (js && flight_esm)
		return __fromManifest(manifest);
		#else
		return null;
		#end
	}

	#if lime
	public override function getAsset(id:String, type:String):Dynamic
	{
		if (__proxy != null)
		{
			return __proxy.getAsset(id, type);
		}
		else
		{
			return super.getAsset(id, type);
		}
	}
	#end

	#if lime
	public override function getAudioBuffer(id:String):AudioBuffer
	{
		if (__proxy != null)
		{
			return __proxy.getAudioBuffer(id);
		}
		else
		{
			return super.getAudioBuffer(id);
		}
	}
	#end

	#if lime
	public override function getBytes(id:String):Bytes
	{
		if (__proxy != null)
		{
			return __proxy.getBytes(id);
		}
		else
		{
			return super.getBytes(id);
		}
	}
	#end

	#if lime
	public override function getFont(id:String):Font
	{
		if (__proxy != null)
		{
			return __proxy.getFont(id);
		}
		else
		{
			return super.getFont(id);
		}
	}
	#end

	#if lime
	public override function getImage(id:String):Image
	{
		if (__proxy != null)
		{
			return __proxy.getImage(id);
		}
		else
		{
			return super.getImage(id);
		}
	}
	#end

	public function getMovieClip(id:String):MovieClip
	{
		#if (js && flight_esm && !lime)
		if (__swf != null) return __swf.getMovieClip(id);
		#end
		return null;
	}

	#if lime
	public override function getPath(id:String):String
	{
		if (__proxy != null)
		{
			return __proxy.getPath(id);
		}
		else
		{
			return super.getPath(id);
		}
	}
	#else
	public function getPath(id:String):String
	{
		#if (js && flight_esm)
		var asset = __assets.get(id);
		return asset == null ? null : __path(asset.path);
		#else
		return null;
		#end
	}
	#end

	#if lime
	public override function getText(id:String):String
	{
		if (__proxy != null)
		{
			return __proxy.getText(id);
		}
		else
		{
			return super.getText(id);
		}
	}
	#end

	#if lime
	public override function isLocal(id:String, type:String):Bool
	{
		if (__proxy != null)
		{
			return __proxy.isLocal(id, type);
		}
		else
		{
			return super.isLocal(id, type);
		}
	}
	#else
	public function isLocal(id:String, type:String):Bool
	{
		#if (js && flight_esm)
		return exists(id, type) && (__loaded.exists(id) || __hasMovieClip(id, type));
		#else
		return false;
		#end
	}
	#end

	#if lime
	public override function list(type:String):Array<String>
	{
		if (__proxy != null)
		{
			return __proxy.list(type);
		}
		else
		{
			return super.list(type);
		}
	}
	#else
	public function list(type:String):Array<String>
	{
		#if (js && flight_esm)
		var ids = [for (id in __assets.keys()) if (exists(id, type)) id];
		if (__swf != null && (type == null || type == (cast AssetType.MOVIE_CLIP : String)))
		{
			for (id in __swf.listMovieClips())
				if (!ids.contains(id)) ids.push(id);
		}
		return ids;
		#else
		return [];
		#end
	}
	#end

	#if lime
	public override function loadAsset(id:String, type:String):Future<Dynamic>
	{
		if (__proxy != null)
		{
			return __proxy.loadAsset(id, type);
		}
		else
		{
			return super.loadAsset(id, type);
		}
	}
	#end

	#if lime
	public override function load():Future<LimeAssetLibrary>
	{
		if (__proxy != null)
		{
			return __proxy.load();
		}
		else
		{
			return super.load();
		}
	}
	#end

	#if lime
	public override function loadAudioBuffer(id:String):Future<AudioBuffer>
	{
		if (__proxy != null)
		{
			return __proxy.loadAudioBuffer(id);
		}
		else
		{
			return super.loadAudioBuffer(id);
		}
	}
	#end

	#if lime
	public override function loadBytes(id:String):Future<Bytes>
	{
		if (__proxy != null)
		{
			return __proxy.loadBytes(id);
		}
		else
		{
			return super.loadBytes(id);
		}
	}
	#end

	#if lime
	public override function loadFont(id:String):Future<Font>
	{
		if (__proxy != null)
		{
			return __proxy.loadFont(id);
		}
		else
		{
			return super.loadFont(id);
		}
	}
	#end

	public static function loadFromBytes(bytes:ByteArray, rootPath:String = null):#if (java && lime) Future<LimeAssetLibrary> #else Future<AssetLibrary> #end
	{
		#if lime
		return AssetManifest.loadFromBytes(bytes, rootPath).then(function(manifest)
		{
			return loadFromManifest(manifest);
		});
		#elseif (js && flight_esm)
		return AssetManifest.loadFromBytes(bytes, rootPath).then(loadFromManifest);
		#else
		return cast Future.withValue(null);
		#end
	}

	public static function loadFromFile(path:String, rootPath:String = null):#if (java && lime) Future<LimeAssetLibrary> #else Future<AssetLibrary> #end
	{
		#if lime
		return AssetManifest.loadFromFile(path, rootPath).then(function(manifest)
		{
			return loadFromManifest(manifest);
		});
		#elseif (js && flight_esm)
		return AssetManifest.loadFromFile(path, rootPath).then(loadFromManifest);
		#else
		return cast Future.withValue(null);
		#end
	}

	public static function loadFromManifest(manifest:AssetManifest):#if (java && lime) Future<LimeAssetLibrary> #else Future<AssetLibrary> #end
	{
		#if lime
		var library:AssetLibrary = cast fromManifest(manifest);

		if (library != null)
		{
			return library.load().then(function(library)
			{
				return Future.withValue(cast library);
			});
		}
		else
		{
			return cast Future.withError("Could not load asset manifest");
		}
		#elseif (js && flight_esm)
		var library = __fromManifest(manifest);
		if (library == null) return cast Future.withError("Unsupported asset manifest");
		var ready = Future.withValue(library);
		for (id in library.__assets.keys())
		{
			if (library.__swfDataPath != null || library.__assets.get(id).preload != false)
			{
				var assetID = id;
				ready = ready.then(_ -> library.__load(assetID).then(_ -> Future.withValue(library)));
			}
		}
		if (library.__swfDataPath != null)
		{
			return ready.then(_ -> library.__load(library.__swfDataPath).then(data -> {
				try
				{
					library.__swf = new FlightSWFLiteLibrary(data, id -> cast library.__loaded.get(id));
					return Future.withValue(library);
				}
				catch (error:Dynamic)
				{
					return cast Future.withError(error);
				}
			}));
		}
		return ready;
		#else
		return cast Future.withValue(null);
		#end
	}

	#if (js && flight_esm)
	@:allow(openfl.utils.Assets)
	private function __get(id:String, type:String):Dynamic
	{
		return exists(id, type) ? __loaded.get(id) : null;
	}

	private function __hasMovieClip(id:String, type:String):Bool
	{
		return __swf != null && (type == null || type == (cast AssetType.MOVIE_CLIP : String)) && __swf.exists(id);
	}

	private static function __fromManifest(manifest:AssetManifest):AssetLibrary
	{
		if (manifest == null) return null;
		var swfLite = manifest.libraryType == FlightSWFLiteLibrary.TYPE;
		if (manifest.libraryType != null && manifest.libraryType != "" && !swfLite) return null;
		var library = new AssetLibrary();
		library.__basePath = manifest.rootPath;
		for (asset in manifest.assets) library.__assets.set(asset.id, asset);
		if (swfLite)
		{
			if (manifest.libraryArgs == null || manifest.libraryArgs.length == 0 || !library.__assets.exists(manifest.libraryArgs[0])) return null;
			library.__swfDataPath = manifest.libraryArgs[0];
		}
		return library;
	}

	private function __path(path:String):String
	{
		if (path == null || __basePath == null || __basePath == "" || path.charAt(0) == "/" || ~/^[a-zA-Z][a-zA-Z0-9+.-]*:/.match(path))
			return path;
		return StringTools.endsWith(__basePath, "/") ? __basePath + path : __basePath + "/" + path;
	}

	@:allow(openfl.utils.Assets)
	private function __load(id:String):Future<Dynamic>
	{
		if (__loaded.exists(id)) return Future.withValue(__loaded.get(id));
		var asset = __assets.get(id);
		var path = __path(asset.path);
		var future:Future<Dynamic> = switch (asset.type)
		{
			case AssetType.IMAGE: cast BitmapData.loadFromFile(path);
			case AssetType.BINARY: cast ByteArray.loadFromFile(path);
			case AssetType.TEXT: ByteArray.loadFromFile(path).then(bytes -> Future.withValue(bytes.toString()));
			case AssetType.FONT:
				if (~/\.(?:ttf|otf|woff2?)(?:[?#].*)?$/i.match(path)) cast Font.loadFromFile(path);
				else
				{
					var promise = new Promise<Dynamic>();
					js.Browser.document.fonts.load("16px " + haxe.Json.stringify(asset.path)).then(_ -> {
						promise.complete(new Font(asset.path));
						return null;
					}, error -> {
						promise.error(error);
						return null;
					});
					promise.future;
				}
			case AssetType.SOUND, AssetType.MUSIC:
				var paths:Array<String> = asset.pathGroup;
				cast (paths == null ? Sound.loadFromFile(path) : Sound.loadFromFiles(paths.map(__path)));
			default: Future.withError("Unsupported asset type for " + id);
		};
		return future.then(asset -> {
			__loaded.set(id, asset);
			return Future.withValue(asset);
		});
	}
	#end

	#if lime
	public override function loadImage(id:String):Future<Image>
	{
		if (__proxy != null)
		{
			return __proxy.loadImage(id);
		}
		else
		{
			return super.loadImage(id);
		}
	}
	#end

	public function loadMovieClip(id:String):Future<MovieClip>
	{
		return Future.withValue(getMovieClip(id));
	}

	#if lime
	public override function loadText(id:String):Future<String>
	{
		if (__proxy != null)
		{
			return __proxy.loadText(id);
		}
		else
		{
			return super.loadText(id);
		}
	}
	#end

	#if lime
	public override function unload():Void
	{
		if (__proxy != null)
		{
			return __proxy.unload();
		}
		else
		{
			return super.unload();
		}
	}
	#else
	public function unload():Void
	{
		#if (js && flight_esm)
		__loaded.clear();
		#end
	}
	#end
}
