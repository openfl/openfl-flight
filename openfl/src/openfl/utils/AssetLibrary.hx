package openfl.utils;

import openfl.display.MovieClip;
#if (!(!lime_flight && lime) && ((js && flight_esm) || (flight >= "0.6.0" && (hl || cpp))))
import openfl.display.BitmapData;
#if (js && flight_esm)
import openfl.utils._internal.FlightSWFLiteLibrary;
#end
import openfl.media.Sound;
import openfl.text.Font;
#end
#if (!lime_flight && lime)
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
class AssetLibrary #if (!lime_flight && lime) extends LimeAssetLibrary #end
{
	#if (!lime_flight && lime)
	@:noCompletion private var __proxy:LimeAssetLibrary;
	#end

	#if (!(!lime_flight && lime) && ((js && flight_esm) || (flight >= "0.6.0" && (hl || cpp))))
	private var __basePath:String;
	#if (js && flight_esm)
	private var __swfDataPath:String;
	private var __swf:FlightSWFLiteLibrary;
	private var __decodedImages:Map<String, BitmapData> = [];
	#end
	private var __assets:Map<String, Dynamic> = [];
	private var __loaded:Map<String, Dynamic> = [];
	private var __pending:Map<String, Promise<Dynamic>> = [];
	private var __loadRevision = 0;
	#end

	public function new()
	{
		#if (!lime_flight && lime)
		super();
		#end
	}

	public function bind(className:String, instance:Dynamic = null):Bool
	{
		return false;
	}

	#if (!lime_flight && lime)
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
		#if (!(!lime_flight && lime) && ((js && flight_esm) || (flight >= "0.6.0" && (hl || cpp))))
		if (__hasMovieClip(id, type)) return true;
		final asset = __assets.get(id);
		if (asset == null) return false;
		final requested:AssetType = cast type;
		return type == null || asset.type == type
			|| ((requested == AssetType.MUSIC || requested == AssetType.SOUND) && (asset.type == AssetType.MUSIC || asset.type == AssetType.SOUND));
		#else
		return false;
		#end
	}
	#end

	public static function fromBundle(bundle:AssetBundle):AssetLibrary
	{
		#if (!lime_flight && lime)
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
		#if ((!lime_flight && lime) || (js && flight_esm) || (flight >= "0.6.0" && (hl || cpp)))
		return cast fromManifest(AssetManifest.fromBytes(bytes, rootPath));
		#else
		return null;
		#end
	}

	public static function fromFile(path:String, rootPath:String = null):AssetLibrary
	{
		#if ((!lime_flight && lime) || (js && flight_esm) || (flight >= "0.6.0" && (hl || cpp)))
		return cast fromManifest(AssetManifest.fromFile(path, rootPath));
		#else
		return null;
		#end
	}

	public static function fromManifest(manifest:AssetManifest):#if (java && (!lime_flight && lime)) LimeAssetLibrary #else AssetLibrary #end
	{
		#if (!lime_flight && lime)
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
		#elseif ((js && flight_esm) || (flight >= "0.6.0" && (hl || cpp)))
		return __fromManifest(manifest);
		#else
		return null;
		#end
	}

	#if (!lime_flight && lime)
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

	#if (!lime_flight && lime)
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

	#if (!lime_flight && lime)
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

	#if (!lime_flight && lime)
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

	#if (!lime_flight && lime)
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
		#if (js && flight_esm && !(!lime_flight && lime))
		if (__swf != null) return __swf.getMovieClip(id);
		#end
		return null;
	}

	#if (!lime_flight && lime)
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
		#if (!(!lime_flight && lime) && ((js && flight_esm) || (flight >= "0.6.0" && (hl || cpp))))
		final asset = __assets.get(id);
		if (asset == null) return null;
		final paths:Array<String> = asset.pathGroup;
		return __path(asset.path != null ? asset.path : (paths == null ? null : paths[0]));
		#else
		return null;
		#end
	}
	#end

	#if (!lime_flight && lime)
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

	#if (!lime_flight && lime)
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
		#if (!(!lime_flight && lime) && ((js && flight_esm) || (flight >= "0.6.0" && (hl || cpp))))
		if (!exists(id, type)) return false;
		return __getLoaded(id) != null || __hasMovieClip(id, type) #if (hl || cpp) || __localPath(id) != null || __embedded(id) != null #end;
		#else
		return false;
		#end
	}
	#end

	#if (!lime_flight && lime)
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
		#if (!(!lime_flight && lime) && ((js && flight_esm) || (flight >= "0.6.0" && (hl || cpp))))
		var ids = [for (id in __assets.keys()) if (exists(id, type)) id];
		#if (js && flight_esm)
		if (__swf != null && (type == null || type == (cast AssetType.MOVIE_CLIP : String)))
		{
			for (id in __swf.listMovieClips())
				if (!ids.contains(id)) ids.push(id);
		}
		#end
		return ids;
		#else
		return [];
		#end
	}
	#end

	#if (!lime_flight && lime)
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

	#if (!lime_flight && lime)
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

	#if (!lime_flight && lime)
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

	#if (!lime_flight && lime)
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

	#if (!lime_flight && lime)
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

	public static function loadFromBytes(bytes:ByteArray, rootPath:String = null):#if (java && (!lime_flight && lime)) Future<LimeAssetLibrary> #else Future<AssetLibrary> #end
	{
		#if (!lime_flight && lime)
		return AssetManifest.loadFromBytes(bytes, rootPath).then(function(manifest)
		{
			return loadFromManifest(manifest);
		});
		#elseif ((js && flight_esm) || (flight >= "0.6.0" && (hl || cpp)))
		try
		{
			return AssetManifest.loadFromBytes(bytes, rootPath).then(loadFromManifest);
		}
		catch (error:Dynamic)
		{
			return cast Future.withError(error);
		}
		#else
		return cast Future.withValue(null);
		#end
	}

	public static function loadFromFile(path:String, rootPath:String = null):#if (java && (!lime_flight && lime)) Future<LimeAssetLibrary> #else Future<AssetLibrary> #end
	{
		#if (!lime_flight && lime)
		return AssetManifest.loadFromFile(path, rootPath).then(function(manifest)
		{
			return loadFromManifest(manifest);
		});
		#elseif ((js && flight_esm) || (flight >= "0.6.0" && (hl || cpp)))
		if (path == null) return cast Future.withError("An asset manifest needs a path");
		return AssetManifest.loadFromFile(path, rootPath).then(loadFromManifest);
		#else
		return cast Future.withValue(null);
		#end
	}

	public static function loadFromManifest(manifest:AssetManifest):#if (java && (!lime_flight && lime)) Future<LimeAssetLibrary> #else Future<AssetLibrary> #end
	{
		#if (!lime_flight && lime)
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
		#elseif ((js && flight_esm) || (flight >= "0.6.0" && (hl || cpp)))
		var library = fromManifest(manifest);
		return library == null ? cast Future.withError("Unsupported asset manifest") : library.load();
		#else
		return cast Future.withValue(null);
		#end
	}

	#if (!(!lime_flight && lime) && ((js && flight_esm) || (flight >= "0.6.0" && (hl || cpp))))
	public function load():Future<AssetLibrary>
	{
		#if (js && flight_esm)
		if (__swfDataPath == null) return __preloadWebAssets();
		#end
		final revision = __loadRevision;
		var ready = Future.withValue(this);
		for (id in __assets.keys())
		{
			if (__assets.get(id).preload != false #if (js && flight_esm) || __swfDataPath != null #end)
			{
				final assetID = id;
				ready = ready.then(_ -> {
					if (__loadRevision != revision) return cast Future.withError("Asset library was unloaded");
					return __load(assetID).then(_ -> Future.withValue(this));
				});
			}
		}

		#if (js && flight_esm)
		if (__swfDataPath != null && __swf == null)
		{
			return ready.then(_ -> {
				if (__loadRevision != revision) return cast Future.withError("Asset library was unloaded");
				if (__swf != null) return Future.withValue(this);
				try
				{
					__swf = new FlightSWFLiteLibrary(__loaded.get(__swfDataPath), id -> cast __loaded.get(id));
					return Future.withValue(this);
				}
				catch (error:Dynamic)
				{
					return cast Future.withError(error);
				}
			});
		}
		#end
		return ready;
	}

	#if (js && flight_esm)
	private function __preloadWebAssets():Future<AssetLibrary>
	{
		final ids = [for (id => asset in __assets) if (asset.preload != false) id];
		var remaining = ids.length;
		if (remaining == 0) return Future.withValue(this);
		final promise = new Promise<AssetLibrary>();
		final revision = __loadRevision;
		function fail(error:Dynamic):Void
		{
			if (!promise.isError) promise.error(error);
		}
		for (id in ids)
		{
			if (promise.isError) break;
			__load(id).onError(fail).onComplete(_ -> {
				if (__loadRevision != revision) fail("Asset library was unloaded");
				else if (--remaining == 0) promise.complete(this);
			});
		}
		return promise.future;
	}
	#end

	@:allow(openfl.utils.Assets)
	private function __get(id:String, type:String):Dynamic
	{
		if (!exists(id, type)) return null;
		final loaded = __getLoaded(id);
		if (loaded != null) return loaded;
		#if (hl || cpp)
		final path = __localPath(id);
		if (path != null)
		{
			try
			{
				final value:Dynamic = switch (__assets.get(id).type)
				{
					case AssetType.IMAGE: BitmapData.fromFile(path);
					case AssetType.FONT: Font.fromFile(path);
					case AssetType.BINARY: ByteArray.fromFile(path);
					case AssetType.TEXT: sys.io.File.getContent(path);
					case AssetType.SOUND, AssetType.MUSIC: Sound.fromFile(path);
					default: null;
				};
				if (value != null) __loaded.set(id, value);
				return value;
			}
			catch (_:Dynamic) {}
		}
		#if (flight >= "0.6.0")
		final embedded = __embedded(id);
		if (embedded != null)
		{
			try
			{
				final value = __decodeEmbedded(id, __assets.get(id).type, ByteArray.fromBytes(embedded));
				if (value != null) __loaded.set(id, value);
				return value;
			}
			catch (_:Dynamic) {}
		}
		#end
		#end
		return null;
	}

	private function __getLoaded(id:String):Dynamic
	{
		final value = __loaded.get(id);
		final bitmap = Std.downcast(value, BitmapData);
		if (bitmap != null && !(@:privateAccess bitmap.__isValid))
		{
			#if (js && flight_esm)
			final decoded = __decodedImages.get(id);
			if (decoded != null)
			{
				final replacement = decoded.clone();
				__loaded.set(id, replacement);
				return replacement;
			}
			#end
			__loaded.remove(id);
			return null;
		}
		return value;
	}

	private function __hasMovieClip(id:String, type:String):Bool
	{
		#if (js && flight_esm)
		return __swf != null && (type == null || type == (cast AssetType.MOVIE_CLIP : String)) && __swf.exists(id);
		#else
		return false;
		#end
	}

	#if (hl || cpp)
	/**
		The bytes of an asset compiled into the application, as Lime's tools embed an `embed="true"` asset on native:
		its manifest entry names a class and no path, and `resource` names the Haxe resource holding the file's bytes.
	**/
	private function __embedded(id:String):haxe.io.Bytes
	{
		final asset = __assets.get(id);
		if (asset == null || asset.path != null) return null;
		final resource:String = Reflect.field(asset, "resource");
		return resource == null ? null : haxe.Resource.getBytes(resource);
	}

	private function __localPath(id:String):String
	{
		final asset = __assets.get(id);
		final path = __path(asset.path);
		if (__isFile(path)) return path;
		final paths:Array<String> = asset.pathGroup;
		if (paths != null)
		{
			for (candidate in paths)
			{
				final resolved = __path(candidate);
				if (__isFile(resolved)) return resolved;
			}
		}
		return null;
	}

	private static function __isFile(path:String):Bool
	{
		return path != null && sys.FileSystem.exists(path) && !sys.FileSystem.isDirectory(path);
	}
	#end

	private static function __fromManifest(manifest:AssetManifest):AssetLibrary
	{
		if (manifest == null || manifest.assets == null) return null;
		final swfLite = #if (js && flight_esm) manifest.libraryType == FlightSWFLiteLibrary.TYPE #else false #end;
		if (manifest.libraryType != null && manifest.libraryType != "" && manifest.libraryType != "lime.utils.AssetLibrary"
			&& manifest.libraryType != "openfl.utils.AssetLibrary" && !swfLite)
			return null;
		var library = new AssetLibrary();
		library.__basePath = manifest.rootPath;
		for (asset in manifest.assets) library.__assets.set(asset.id, asset);
		#if (js && flight_esm)
		if (swfLite)
		{
			if (manifest.libraryArgs == null || manifest.libraryArgs.length == 0 || !library.__assets.exists(manifest.libraryArgs[0])) return null;
			library.__swfDataPath = manifest.libraryArgs[0];
		}
		#end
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
		final loaded = __getLoaded(id);
		if (loaded != null) return Future.withValue(loaded);
		final shared = __pending.get(id);
		if (shared != null) return shared.future;

		final asset = __assets.get(id);
		if (asset == null) return Future.withError("Could not load asset " + id);
		final promise = new Promise<Dynamic>();
		__pending.set(id, promise);
		function fail(error:Dynamic):Void
		{
			if (__pending.get(id) == promise) __pending.remove(id);
			promise.error(error);
		}

		final path = __path(asset.path);
		var future:Future<Dynamic>;
		try
		{
			#if (flight >= "0.6.0" && (hl || cpp))
			final embedded = __embedded(id);
			if (embedded != null) future = __loadEmbedded(id, asset.type, ByteArray.fromBytes(embedded));
			else
			#end
			future = switch (asset.type)
			{
				case AssetType.IMAGE:
					#if (flight >= "0.6.0" && (hl || cpp))
					ByteArray.loadFromFile(path).then(bytes -> {
						final bitmap = BitmapData.fromBytes(bytes);
						if (bitmap.width == 0 || bitmap.height == 0) return Future.withError('Could not decode image asset $id');
						return Future.withValue(bitmap);
					});
					#else
					cast BitmapData.loadFromFile(path);
					#end
				case AssetType.BINARY: cast ByteArray.loadFromFile(path);
				case AssetType.TEXT: ByteArray.loadFromFile(path).then(bytes -> Future.withValue(bytes.toString()));
				case AssetType.FONT: cast __loadFont(path, asset.path);
				case AssetType.SOUND, AssetType.MUSIC:
					final paths:Array<String> = asset.pathGroup;
					cast (paths == null ? Sound.loadFromFile(path) : Sound.loadFromFiles(paths.map(__path)));
				default: Future.withError("Unsupported asset type for " + id);
			};
		}
		catch (error:Dynamic)
		{
			fail(error);
			return promise.future;
		}
		future.onProgress(promise.progress).onError(fail).onComplete(value -> {
			if (__pending.get(id) != promise) return;
			__pending.remove(id);
			#if (js && flight_esm)
			if (asset.type == AssetType.FONT && value != null) (cast value : Font).__registerAssetFont();
			// Browser fetch and decode are asynchronous, but getBitmapData must be
			// able to restore a disposed preloaded asset synchronously.
			if (asset.type == AssetType.IMAGE && value != null) __decodedImages.set(id, (cast value : BitmapData).clone());
			#end
			__loaded.set(id, value);
			promise.complete(value);
		});
		return promise.future;
	}

	#if (flight >= "0.6.0" && (hl || cpp))
	private function __loadEmbedded(id:String, type:AssetType, bytes:ByteArray):Future<Dynamic>
	{
		final value = __decodeEmbedded(id, type, bytes);
		return value == null ? Future.withError('Could not decode asset $id') : Future.withValue(value);
	}

	// Decodes an embedded asset's bytes as its copied file would be read
	private static function __decodeEmbedded(id:String, type:AssetType, bytes:ByteArray):Dynamic
	{
		return switch (type)
		{
			case AssetType.IMAGE:
				final bitmap = BitmapData.fromBytes(bytes);
				bitmap == null || bitmap.width == 0 || bitmap.height == 0 ? null : bitmap;
			case AssetType.BINARY: bytes;
			case AssetType.TEXT: bytes.toString();
			case AssetType.FONT:
				// Matched by its id where a file path would be, as a font copied beside the application is
				final font = Font.fromBytes(bytes);
				if (font != null) @:privateAccess font.__loadedPath = id;
				font;
			case AssetType.SOUND, AssetType.MUSIC: @:privateAccess Sound.__fromNativeBytes(bytes);
			default: null;
		};
	}
	#end

	private function __loadFont(path:String, name:String):Future<Font>
	{
		if (path == null) return cast Future.withError("A font asset needs a path or family");
		if (~/\.(?:ttf|otf|woff2?)(?:[?#].*)?$/i.match(path)) return Font.loadFromFile(path);
		#if (js && flight_esm)
		final promise = new Promise<Font>();
		js.Browser.document.fonts.load("16px " + haxe.Json.stringify(name)).then(_ -> {
			promise.complete(new Font(name));
			return null;
		}, error -> {
			promise.error(error);
			return null;
		});
		return promise.future;
		#else
		return __isFile(path) ? Font.loadFromFile(path) : Font.loadFromName(name);
		#end
	}
	#end

	#if (!lime_flight && lime)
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

	#if (!lime_flight && lime)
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

	#if (!lime_flight && lime)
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
		#if (!(!lime_flight && lime) && ((js && flight_esm) || (flight >= "0.6.0" && (hl || cpp))))
		final loads = [for (pending in __pending) pending];
		__loadRevision++;
		__pending.clear();
		__loaded.clear();
		#if (js && flight_esm)
		__swf = null;
		__decodedImages.clear();
		#end
		for (pending in loads) pending.error("Asset library was unloaded");
		#end
	}
	#end
}
