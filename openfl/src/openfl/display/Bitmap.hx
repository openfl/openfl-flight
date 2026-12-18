package openfl.display;

#if !flash
import openfl.display._internal.BitmapSpriteTexture;
#if !(flight >= "0.6.0" && (hl || cpp))
import openfl.display._internal.BitmapSpriteTexture.SpriteTextureHandle;
#end
import openfl.geom.Matrix;
import openfl.geom.Point;
import openfl.geom.Rectangle;
#if openfl_flight_web
import openfl.display._internal.FlightWebGraphicsShaders;
#elseif openfl_flight_desktop_tiles
import openfl.display._internal.FlightDesktopTiles;
#end
#if (js && html5)
import js.html.ImageElement;
#end

/**
	The Bitmap class represents display objects that represent bitmap images.
	These can be images that you load with the `openfl.Assets` or
	`openfl.display.Loader` classes, or they can be images that you
	create with the `Bitmap()` constructor.

	The `Bitmap()` constructor allows you to create a Bitmap
	object that contains a reference to a BitmapData object. After you create a
	Bitmap object, use the `addChild()` or `addChildAt()`
	method of the parent DisplayObjectContainer instance to place the bitmap on
	the display list.

	A Bitmap object can share its BitmapData reference among several Bitmap
	objects, independent of translation or rotation properties. Because you can
	create multiple Bitmap objects that reference the same BitmapData object,
	multiple display objects can use the same complex BitmapData object without
	incurring the memory overhead of a BitmapData object for each display
	object instance.

	A BitmapData object can be drawn to the screen by a Bitmap object in one
	of two ways: by using the default hardware renderer with a single hardware surface,
	or by using the slower software renderer when 3D acceleration is not available.

	If you would prefer to perform a batch rendering command, rather than using a
	single surface for each Bitmap object, you can also draw to the screen using the
	`openfl.display.Tilemap` class.

	**Note:** The Bitmap class is not a subclass of the InteractiveObject
	class, so it cannot dispatch mouse events. However, you can use the
	`addEventListener()` method of the display object container that
	contains the Bitmap object.

	@see [Working with bitmaps](https://books.openfl.org/openfl-developers-guide/working-with-bitmaps/)
	@see [The Bitmap and BitmapData classes](https://books.openfl.org/openfl-developers-guide/working-with-bitmaps/the-bitmap-and-bitmapdata-classes.html)
	@see [Manipulating pixels](https://books.openfl.org/openfl-developers-guide/working-with-bitmaps/manipulating-pixels.html)
	@see [Copying bitmap data](https://books.openfl.org/openfl-developers-guide/working-with-bitmaps/copying-bitmap-data.html)
	@see [Compressing bitmap data](https://books.openfl.org/openfl-developers-guide/working-with-bitmaps/compressing-bitmap-data.html)
	@see [Making textures with noise functions](https://books.openfl.org/openfl-developers-guide/working-with-bitmaps/making-textures-with-noise-functions.html)
	@see [Scrolling bitmaps](https://books.openfl.org/openfl-developers-guide/working-with-bitmaps/scrolling-bitmaps.html)
	@see [Display programming](https://books.openfl.org/openfl-developers-guide/display-programming/)
	@see [Basics of display programming](https://books.openfl.org/openfl-developers-guide/display-programming/basics-of-display-programming.html)
	@see [Core display classes](https://books.openfl.org/openfl-developers-guide/display-programming/core-display-classes.html)
	@see [Choosing a display object subclass](https://books.openfl.org/openfl-developers-guide/display-programming/working-with-display-objects/choosing-a-displayobject-subclass.html)
	@see `openfl.display.BitmapData`
**/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(openfl.display.BitmapData)
@:access(openfl.display.Graphics)
@:access(openfl.display.Shader)
@:access(openfl.geom.ColorTransform)
@:access(openfl.geom.Matrix)
@:access(openfl.geom.Rectangle)
class Bitmap extends DisplayObject
{
	/**
		The BitmapData object being referenced.
	**/
	public var bitmapData(get, set):BitmapData;

	/**
		Controls whether or not the Bitmap object is snapped to the nearest pixel.
		This value is ignored in the native and HTML5 targets.
		The PixelSnapping class includes possible values:

		* `PixelSnapping.NEVER` - No pixel snapping occurs.
		* `PixelSnapping.ALWAYS` - The image is always snapped to
		the nearest pixel, independent of transformation.
		* `PixelSnapping.AUTO` - The image is snapped to the
		nearest pixel if it is drawn with no rotation or skew and it is drawn at a
		scale factor of 99.9% to 100.1%. If these conditions are satisfied, the
		bitmap image is drawn at 100% scale, snapped to the nearest pixel.
		When targeting Flash Player, this value allows the image to be drawn as fast
		as possible using the internal vector renderer.

	**/
	public var pixelSnapping:PixelSnapping;

	/**
		Controls whether or not the bitmap is smoothed when scaled. If
		`true`, the bitmap is smoothed when scaled. If
		`false`, the bitmap is not smoothed when scaled.
	**/
	public var smoothing(default, set):Bool;

	#if (js && html5)
	@:noCompletion private var __image:ImageElement;
	#end
	@:noCompletion private var __bitmapData:BitmapData;
	#if !(flight >= "0.6.0" && (hl || cpp))
	@:noCompletion private var __flightTexture:SpriteTextureHandle;
	#end
	@:noCompletion private var __imageVersion:Int;
	@:noCompletion private var __textureSmoothing:Bool;

	#if openfljs
	@:noCompletion private static function __init__()
	{
		untyped Object.defineProperty(Bitmap.prototype, "bitmapData", {
			get: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function () { return this.get_bitmapData (); }"),
			set: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function (v) { return this.set_bitmapData (v); }")
		});
	}
	#end

	/**
		Initializes a Bitmap object to refer to the specified BitmapData object.

		@param	bitmapData	The BitmapData object being referenced.
		@param	pixelSnapping	Whether or not the Bitmap object is snapped to the nearest pixel.
		@param	smoothing	Whether or not the bitmap is smoothed when scaled. For example, the following examples
		show the same bitmap scaled by a factor of 3, with `smoothing` set to `false` (left) and `true` (right):

		![A bitmap without smoothing.](/images/bitmap_smoothing_off.jpg) ![A bitmap with smoothing.](bitmap_smoothing_on.jpg)
	**/
	public function new(bitmapData:BitmapData = null, pixelSnapping:PixelSnapping = null, smoothing:Bool = false)
	{
		super();

		__bitmapData = bitmapData;
		if (__bitmapData != null) __bitmapData.__bitmapUsers.push(this);
		this.pixelSnapping = pixelSnapping;
		this.smoothing = smoothing;

		if (pixelSnapping == null)
		{
			this.pixelSnapping = PixelSnapping.AUTO;
		}

		__syncBitmapData();
	}

	@:noCompletion private override function __enterFrame(deltaTime:Int):Void
	{
		__syncBitmapSampling();

		if (__bitmapData != null && __bitmapData.image != null && __bitmapData.image.version != __imageVersion)
		{
			__setRenderDirty();
		}
	}

	@:noCompletion private override function __update(transformOnly:Bool, updateChildren:Bool):Void
	{
		if (!transformOnly) __syncBitmapSampling();
		super.__update(transformOnly, updateChildren);
		#if openfl_flight_web
		if (!transformOnly) FlightWebGraphicsShaders.attachSprite(cast __flightNode, __worldShader, __bitmapData, __localBounds);
		#end
	}

	#if openfl_flight_desktop_tiles
	private var __desktopShaderAttached:Bool = false;

	@:noCompletion private function __syncDesktopShader():Void
	{
		if (__worldShader != null && __bitmapData != null)
		{
			__worldShader.__attachDesktopShader(__flightNode);
			__desktopShaderAttached = true;
		}
		else if (__desktopShaderAttached)
		{
			FlightDesktopTiles.setShader(__flightNode, null, null);
			__desktopShaderAttached = false;
		}
	}
	#end

	@:noCompletion private override function __getBounds(rect:Rectangle, matrix:Matrix):Void
	{
		final width = __bitmapData == null ? 0 : __bitmapData.width;
		final height = __bitmapData == null ? 0 : __bitmapData.height;
		final bounds = DisplayObject.__transformRectangle(new Rectangle(0, 0, width, height), matrix);
		@:privateAccess rect.__expand(bounds.x, bounds.y, bounds.width, bounds.height);
	}

	@:noCompletion private override function __hasBoundsContent():Bool return true;

	@:noCompletion private override function __hitTest(x:Float, y:Float, shapeFlag:Bool):Bool
	{
		if (__bitmapData == null || !__allowsHit(x, y)) return false;
		var local = globalToLocal(new Point(x, y));
		return local.x > 0 && local.y > 0 && local.x <= __bitmapData.width && local.y <= __bitmapData.height;
	}

	// Get & Set Methods
	@:noCompletion private function get_bitmapData():BitmapData
	{
		return __bitmapData;
	}

	@:noCompletion private function set_bitmapData(value:BitmapData):BitmapData
	{
		if (__bitmapData != null) __bitmapData.__bitmapUsers.remove(this);
		__bitmapData = value;
		if (__bitmapData != null) __bitmapData.__bitmapUsers.push(this);
		smoothing = false;
		__syncBitmapData();
		__imageVersion = -1;

		return __bitmapData;
	}

	@:noCompletion private override function set_height(value:Float):Float
	{
		if (__bitmapData != null)
		{
			scaleY = value / __bitmapData.height; // get_height();
		}
		else
		{
			scaleY = 0;
		}
		return value;
	}

	@:noCompletion private function set_smoothing(value:Bool):Bool
	{
		if (smoothing != value)
		{
			smoothing = value;
			__setRenderDirty();
		}
		return value;
	}

	@:noCompletion private override function set_width(value:Float):Float
	{
		if (__bitmapData != null)
		{
			scaleX = value / __bitmapData.width; // get_width();
		}
		else
		{
			scaleX = 0;
		}
		return value;
	}

	@:noCompletion private function __syncBitmapData():Void
	{
		__textureSmoothing = __shouldSmooth();
		var bitmap = __bitmapData == null ? null : __bitmapData.__flightBitmap;
		// A bitmap with no pixels (OpenFL allows a 0 width or height) draws nothing; the browser's canvas
		// renderer cannot make an image of it.
		if (bitmap != null && (__bitmapData.width <= 0 || __bitmapData.height <= 0)) bitmap = null;
		#if (flight >= "0.6.0" && (hl || cpp))
		BitmapSpriteTexture.assign(cast __flightNode, bitmap, __textureSmoothing);
		#else
		__flightTexture = BitmapSpriteTexture.assign(cast __flightNode, bitmap, __textureSmoothing);
		#end
		if (__bitmapData == null || __bitmapData.__flightBitmap == null)
		{
			__setLocalBounds(null);
		}
		else
		{
			__setLocalBounds(new Rectangle(0, 0, __bitmapData.width, __bitmapData.height));
		}
		__setRenderDirty();
	}

	private inline function __shouldSmooth():Bool
	{
		return smoothing && (stage == null || stage.quality != StageQuality.LOW);
	}

	private inline function __syncBitmapSampling():Void
	{
		if (__shouldSmooth() != __textureSmoothing) __syncBitmapData();
	}
}
#else
typedef Bitmap = flash.display.Bitmap;
#end
