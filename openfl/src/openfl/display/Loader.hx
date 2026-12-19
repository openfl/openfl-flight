package openfl.display;

#if !flash
#if openfl_flight_web
import flight.esm.Image as FlightImage;
import flight.esm.types.image_contract.Types.ImageResourceReference as FlightImageResourceReference;
import js.lib.Uint8Array as FlightUInt8Array;
import openfl.system.ImageDecodingPolicy;
#elseif !openfl_flight_native_host
import flight.Image as FlightImage;
import flight.types.ImageResourceReference as FlightImageResourceReference;
import flight._internal._UInt8Array as FlightUInt8Array;
#end
#if (openfl_flight_native_host || openfl_flight_web)
import openfl.events.HTTPStatusEvent;
import openfl.events.ProgressEvent;
import openfl.events.SecurityErrorEvent;
import openfl.net.URLLoader;
import openfl.net.URLLoaderDataFormat;
#end
import openfl.errors.Error;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import openfl.events.UncaughtErrorEvents;
import openfl.net.URLRequest;
import openfl.system.LoaderContext;
import openfl.utils.ByteArray;

#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(openfl.display.LoaderInfo)
class Loader extends DisplayObjectContainer
{
	@:noCompletion private static var __registeredLoaders:Array<IDisplayObjectLoader>;

	public var content(default, null):DisplayObject;
	public var contentLoaderInfo(default, null):LoaderInfo;
	public var uncaughtErrorEvents(default, null):UncaughtErrorEvents;

	#if (openfl_flight_native_host || openfl_flight_web)
	private var __urlLoader:URLLoader;
	private var __loadGeneration:Int = 0;
	#end
	#if !openfl_flight_native_host
	@:noCompletion private var __flightImageReference:FlightImageResourceReference;
	#end
	@:noCompletion private var __unloaded:Bool;

	public function new()
	{
		super();
		contentLoaderInfo = LoaderInfo.create(this);
		uncaughtErrorEvents = contentLoaderInfo.uncaughtErrorEvents;
		__unloaded = true;
	}

	public override function addChild(child:DisplayObject):DisplayObject
	{
		throw new Error("Error #2069: The Loader class does not implement this method.", 2069);
	}

	public override function addChildAt(child:DisplayObject, index:Int):DisplayObject
	{
		throw new Error("Error #2069: The Loader class does not implement this method.", 2069);
	}

	#if !openfl_strict
	public function close():Void
	{
		#if (openfl_flight_native_host || openfl_flight_web)
		__stopImageLoad();
		#end
		#if !openfl_flight_native_host
		__flightImageReference = null;
		#end
	}
	#end

	public function load(request:URLRequest, context:LoaderContext = null):Void
	{
		unload();
		if (request == null)
		{
			__dispatchError("URLRequest must not be null");
			return;
		}
		#if (openfl_flight_native_host || openfl_flight_web)
		final generation = __loadGeneration;
		#end
		contentLoaderInfo.dispatchEvent(new Event(Event.OPEN));
		#if (openfl_flight_native_host || openfl_flight_web)
		if (generation != __loadGeneration) return;
		#end
		contentLoaderInfo.url = request.url;
		__unloaded = false;

		if (__registeredLoaders != null)
		{
			var i = __registeredLoaders.length;
			while (i > 0)
			{
				i--;
				var registeredLoader = __registeredLoaders[i];
				var future = registeredLoader.load(request, context, contentLoaderInfo);
				if (future != null)
				{
					future.onComplete(content -> Loader_onComplete(content));
					future.onProgress(Loader_onProgress);
					future.onError(Loader_onError);
					return;
				}
			}
		}

		#if openfl_flight_native_host
		__requestImage(request);
		#else
		#if openfl_flight_web
		if (context != null && context.imageDecodingPolicy == ImageDecodingPolicy.ON_LOAD)
		{
			__requestImage(request);
			return;
		}
		#end
		__flightImageReference = FlightImage.createExternalImageResourceReference(request.url);
		contentLoaderInfo.__setFlightResourceReference(__flightImageReference);
		#end
	}

	public function loadBytes(buffer:ByteArray, context:LoaderContext = null):Void
	{
		if (buffer == null)
		{
			__dispatchError("ByteArray must not be null");
			return;
		}
		#if openfl_flight_native_host
		unload();
		__unloaded = false;
		var bitmap = BitmapData.fromBytes(buffer);
		if (bitmap != null && (bitmap.width == 0 || bitmap.height == 0))
		{
			bitmap.dispose();
			bitmap = null;
		}
		// The stock byte loader attaches an empty Bitmap when decoding returns no image.
		contentLoaderInfo.width = bitmap == null ? 0 : bitmap.width;
		contentLoaderInfo.height = bitmap == null ? 0 : bitmap.height;
		Loader_onComplete(new Bitmap(bitmap), false);
		#else
		#if openfl_flight_web
		if (context != null && context.imageDecodingPolicy == ImageDecodingPolicy.ON_LOAD)
		{
			unload();
			__unloaded = false;
			__loadImageBytes(buffer);
			return;
		}
		__stopImageLoad();
		#end
		var bytes = new FlightUInt8Array(buffer.length);
		for (i in 0...buffer.length) bytes[i] = buffer[i];
		__flightImageReference = FlightImage.createEmbeddedImageResourceReference(bytes);
		contentLoaderInfo.__setFlightResourceReference(__flightImageReference);
		Loader_onComplete(new Bitmap(new BitmapData(0, 0)));
		#end
	}

	#if (openfl_flight_native_host || openfl_flight_web)
	private function __requestImage(request:URLRequest):Void
	{
		final loader = new URLLoader();
		loader.dataFormat = URLLoaderDataFormat.BINARY;
		__urlLoader = loader;
		loader.addEventListener(Event.COMPLETE, _ -> {
			if (__urlLoader != loader) return;
			__urlLoader = null;
			__loadImageBytes(cast loader.data);
		});
		loader.addEventListener(ProgressEvent.PROGRESS, (event:ProgressEvent) -> {
			if (__urlLoader == loader) Loader_onProgress(Std.int(event.bytesLoaded), Std.int(event.bytesTotal));
		});
		loader.addEventListener(HTTPStatusEvent.HTTP_STATUS, event -> {
			if (__urlLoader == loader) contentLoaderInfo.dispatchEvent(event.clone());
		});
		loader.addEventListener(IOErrorEvent.IO_ERROR, (event:IOErrorEvent) -> {
			if (__urlLoader != loader) return;
			__urlLoader = null;
			contentLoaderInfo.dispatchEvent(event.clone());
		});
		loader.addEventListener(SecurityErrorEvent.SECURITY_ERROR, event -> {
			if (__urlLoader != loader) return;
			__urlLoader = null;
			contentLoaderInfo.dispatchEvent(event.clone());
		});
		loader.load(request);
	}

	private function __stopImageLoad():Void
	{
		__loadGeneration++;
		final loader = __urlLoader;
		__urlLoader = null;
		if (loader != null) loader.close();
	}

	private function __loadImageBytes(bytes:ByteArray):Void
	{
		final generation = __loadGeneration;
		#if openfl_flight_web
		BitmapData.loadFromBytes(bytes).onComplete(bitmap -> __completeImage(bytes, bitmap, generation)).onError(error -> {
			if (generation == __loadGeneration) __dispatchError(error);
		});
		#else
		__completeImage(bytes, BitmapData.fromBytes(bytes), generation);
		#end
	}

	private function __completeImage(bytes:ByteArray, bitmap:BitmapData, generation:Int):Void
	{
		if (generation != __loadGeneration)
		{
			if (bitmap != null) bitmap.dispose();
			return;
		}
		if (bitmap == null || bitmap.width == 0 || bitmap.height == 0)
		{
			if (bitmap != null) bitmap.dispose();
			__dispatchError("Invalid encoded image data");
			return;
		}
		contentLoaderInfo.bytes = bytes;
		contentLoaderInfo.width = bitmap.width;
		contentLoaderInfo.height = bitmap.height;
		if (contentLoaderInfo.bytesLoaded != bytes.length) Loader_onProgress(bytes.length, bytes.length);
		if (generation == __loadGeneration) Loader_onComplete(new Bitmap(bitmap), true);
		else bitmap.dispose();
	}
	#end

	public static function registerLoader(loader:IDisplayObjectLoader):Void
	{
		if (loader == null) return;
		if (__registeredLoaders == null) __registeredLoaders = [];
		__registeredLoaders.remove(loader);
		__registeredLoaders.push(loader);
	}

	public override function removeChild(child:DisplayObject):DisplayObject
	{
		if (child == content) return super.removeChild(child);
		throw new Error("Error #2069: The Loader class does not implement this method.", 2069);
	}

	public override function removeChildAt(index:Int):DisplayObject
	{
		throw new Error("Error #2069: The Loader class does not implement this method.", 2069);
	}

	public override function setChildIndex(child:DisplayObject, index:Int):Void
	{
		throw new Error("Error #2069: The Loader class does not implement this method.", 2069);
	}

	public function unload():Void
	{
		#if (openfl_flight_native_host || openfl_flight_web)
		__stopImageLoad();
		#end
		if (!__unloaded)
		{
			if (content != null && content.parent == this)
			{
				super.removeChild(content);
			}
			if (content != null && content.__loaderInfo == contentLoaderInfo) content.__loaderInfo = null;

			content = null;
			#if !openfl_flight_native_host
			__flightImageReference = null;
			contentLoaderInfo.__setFlightResourceReference(null);
			#end
			contentLoaderInfo.url = null;
			contentLoaderInfo.contentType = null;
			contentLoaderInfo.content = null;
			contentLoaderInfo.bytes = null;
			contentLoaderInfo.bytesLoaded = 0;
			contentLoaderInfo.bytesTotal = 0;
			contentLoaderInfo.width = 0;
			contentLoaderInfo.height = 0;
			__unloaded = true;
			contentLoaderInfo.dispatchEvent(new Event(Event.UNLOAD));
		}
	}

	public function unloadAndStop(gc:Bool = true):Void
	{
		unload();
	}

	@:noCompletion private function __dispatchError(error:Any):Void
	{
		var event = new IOErrorEvent(IOErrorEvent.IO_ERROR);
		event.text = Std.string(error);
		contentLoaderInfo.dispatchEvent(event);
	}

	@:noCompletion private function Loader_onComplete(content:DisplayObject, dispatchInit:Bool = #if openfl_flight_native_host true #else false #end):Void
	{
		this.content = content;
		if (content != null)
		{
			contentLoaderInfo.content = content;
			// As in Flash, the loaded root reports this load's LoaderInfo, on the display list or not.
			content.__loaderInfo = contentLoaderInfo;
			LoaderInfo.__registerDefinition(content, contentLoaderInfo);
			if (contentLoaderInfo.width == -1 || contentLoaderInfo.height == -1)
			{
				contentLoaderInfo.width = Std.int(content.width);
				contentLoaderInfo.height = Std.int(content.height);
			}
			super.addChildAt(content, 0);
			if (dispatchInit)
			{
				contentLoaderInfo.dispatchEvent(new Event(Event.INIT));
				if (this.content != content) return;
			}
			contentLoaderInfo.dispatchEvent(new Event(Event.COMPLETE));
		}
	}

	@:noCompletion private function Loader_onError(error:Any):Void
	{
		__dispatchError(error);
	}

	@:noCompletion private function Loader_onProgress(bytesLoaded:Int, bytesTotal:Int):Void
	{
		contentLoaderInfo.__update(bytesLoaded, bytesTotal);
	}
}
#else
typedef Loader = flash.display.Loader;
#end
