package openfl.display;

#if !flash
import lime._internal.flight.PixelAlpha;
#if (js && flight_esm && flight >= "0.6.0")
import flight.esm.Bitmap as FlightBitmap;
import flight.esm.HostWeb;
import lime._internal.flight.WebImageCodecs;
import js.lib.Uint8Array as FlightUInt8ClampedArray;
import js.lib.Uint8Array as FlightUInt8Array;
import openfl.utils.Promise;
#elseif (flight >= "0.6.0" && (hl || cpp))
import openfl.display._internal.NativeBitmapOperations as FlightBitmap;
#end
import openfl.display._internal.BitmapStorage;
import openfl.display._internal.BitmapStorage.BitmapHandle as FlightBitmapHandle;
import openfl.display._internal.BitmapBufferGeometry;
import openfl.display._internal.BitmapFilterBlur;
#if (flight >= "0.6.0" && (hl || cpp))
import lime._internal.flight.NativeImageCodecs;
import lime._internal.flight.DecodedImagePixels;
#end
#if openfl_flight_web
import flight.esm.Node as FlightNode;
import js.Browser;
import js.html.webgl.WebGL2RenderingContext;
import openfl.display._internal.FlightWebAlternateFrame;
import openfl.display._internal.FlightWebCaptureState;
import openfl.display._internal.FlightWebFrame;
#end
import openfl.Vector;
import openfl.display.BlendMode as OpenFLBlendMode;
import openfl.display3D.Context3D;
import openfl.display3D.Context3DTextureFormat;
import openfl.display3D.IndexBuffer3D;
import openfl.display3D.VertexBuffer3D;
import openfl.display3D.textures.RectangleTexture;
import openfl.display3D.textures.TextureBase;
import openfl.display._internal.PerlinNoise;
import openfl.errors.Error;
import openfl.errors.TypeError;
import openfl.filters.BitmapFilter;
import openfl.filters.BevelFilter;
import openfl.filters.BlurFilter;
import openfl.filters.ColorMatrixFilter;
import openfl.filters.ConvolutionFilter;
import openfl.filters.DisplacementMapFilter;
import openfl.filters.DropShadowFilter;
import openfl.filters.GlowFilter;
import openfl.geom.ColorTransform;
import openfl.geom.Matrix;
import openfl.geom.Point;
import openfl.geom.Rectangle;
import openfl.utils.ByteArray;
import openfl.utils.Endian;
import openfl.utils.Future;
import openfl.utils.Object;
#if lime
import lime.graphics.Image;
import lime.graphics.cairo.CairoImageSurface;
#end
#if (js && html5)
import js.html.CanvasElement;
#end

/**
	Provides the OpenFL bitmap API while platform pixel storage, codecs, filters,
	and rendering are implemented through Flight.
**/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(openfl.display3D.textures.TextureBase)
@:access(openfl.display.Application)
@:access(openfl.display.Bitmap)
@:access(openfl.display.DisplayObject)
@:access(openfl.display.Window)
@:access(openfl.filters.BitmapFilter)
#if (flight >= "0.6.0" && ((js && html5 && flight_esm) || hl || cpp))
@:autoBuild(openfl.utils._internal.BitmapDataMacro.embed())
#end
class BitmapData implements IBitmapDrawable
{
	#if openfl_flight_web
	@:noCompletion private static var __captureCanvas:CanvasElement;
	@:noCompletion private static var __captureFrame:FlightWebFrame;
	@:noCompletion private static var __captureWithoutWebGl:Bool = false;
	private static var __textCaptureCanvas:CanvasElement;
	private static var __textCaptureFrame:FlightWebAlternateFrame;
	#end

	public var height(default, null):Int;
	@SuppressWarnings("checkstyle:Dynamic")
	public var image(get, null):#if lime Image #else Dynamic #end;
	@:beta public var readable(default, null):Bool;
	public var rect(default, null):Rectangle;
	public var transparent(default, null):Bool;
	public var width(default, null):Int;

	@:noCompletion private var __asset:Bool;
	@:noCompletion private var __blendMode:BlendMode;
	// The Flight bitmap. Read through __bitmap, which first writes back edits made through image
	@:noCompletion private var __bitmap(get, set):FlightBitmapHandle;
	@:noCompletion private var __bitmapStorage:FlightBitmapHandle;
	#if lime
	// image as a Lime Image kept in step with the Flight bitmap: made on first read, refreshed on read when the
	// bitmap changed since (its Flight version or handle), and written back before the bitmap is next used when
	// the image's version moved
	@:noCompletion private var __image:Image;
	@:noCompletion private var __imageVersion:Int;
	@:noCompletion private var __imageBitmapVersion:Float;
	@:noCompletion private var __imageBitmapStorage:FlightBitmapHandle;
	#end
	#if openfl_flight_native_host
	private var __nativeBitmapGeneration:Int = 0;
	private var __fullFillVersion:Null<Int>;
	private var __fullFillColor:Int;
	#end
	@:noCompletion private var __bitmapUsers:Array<Bitmap>;
	@:noCompletion private var __drawableType:Any;
	@:noCompletion private var __flightBitmap(get, never):FlightBitmapHandle;
	@:noCompletion private var __isMask:Bool;
	@:noCompletion private var __isValid:Bool;
	@:noCompletion private var __indexBuffer:IndexBuffer3D;
	@:noCompletion private var __indexBufferContext:Context3D;
	@:noCompletion private var __indexBufferGrid:Rectangle;
	@:noCompletion private var __mask:DisplayObject;
	@:noCompletion private var __renderable:Bool;
	@:noCompletion private var __renderTransform:Matrix;
	@:noCompletion private var __scrollRect:Rectangle;
	@:noCompletion private var __texture:TextureBase;
	private var __textureVersion:Null<Float>;
	#if (lime && lime_cairo && flight >= "0.6.0" && (hl || cpp))
	@:noCompletion private var __cairoView:openfl.display._internal.BitmapCairoView;
	#end
	@:noCompletion private var __transform:Matrix;
	@:noCompletion private var __vertexBuffer:VertexBuffer3D;
	@:noCompletion private var __vertexBufferContext:Context3D;
	@:noCompletion private var __vertexBufferGrid:Rectangle;
	@:noCompletion private var __vertexBufferWidth:Float;
	@:noCompletion private var __vertexBufferHeight:Float;
	@:noCompletion private var __vertexBufferScaleX:Float;
	@:noCompletion private var __vertexBufferScaleY:Float;
	@:noCompletion private var __worldAlpha:Float;
	@:noCompletion private var __worldColorTransform:ColorTransform;
	@:noCompletion private var __worldTransform:Matrix;

	public function new(width:Int, height:Int, transparent:Bool = true, fillColor:UInt = 0xFFFFFFFF)
	{
		this.width = width < 0 ? 0 : width;
		this.height = height < 0 ? 0 : height;
		this.transparent = transparent;
		readable = true;
		__isValid = true;
		__bitmapUsers = [];
		__renderable = true;
		rect = new Rectangle(0, 0, this.width, this.height);
		var color:Int = cast fillColor;
		if (!transparent) color = 0xFF000000 | (color & 0xFFFFFF);
		__bitmap = BitmapStorage.createPremultiplied(this.width, this.height, __argbToFlight(color, true));
	}

	public function applyFilter(sourceBitmapData:BitmapData, sourceRect:Rectangle, destPoint:Point, filter:BitmapFilter):Void
	{
		__applyFilter(sourceBitmapData, sourceRect, destPoint, filter);
	}

	@:noCompletion private function __applyFilter(sourceBitmapData:BitmapData, sourceRect:Rectangle, destPoint:Point, filter:BitmapFilter,
			?prepareOriginal:BitmapData->Void):Void
	{
		final missingArgument = if (sourceBitmapData == null) "sourceBitmapData" else if (sourceRect == null) "sourceRect"
			else if (destPoint == null) "destPoint" else if (filter == null) "filter" else null;
		if (missingArgument != null)
		{
			final error = new TypeError('Error #2007: Parameter $missingArgument must be non-null.');
			@:privateAccess error.errorID = 2007;
			throw error;
		}
		if (!readable || __bitmap == null || !sourceBitmapData.readable || sourceBitmapData.__bitmap == null) return;

		#if (flight >= "0.6.0" && (hl || cpp || (js && flight_esm)))
		// Flash filters the source bitmap. Bevels, convolution and the inner, knockout and hidden-object glow
		// and shadow modes run through the CPU passes the display list uses, on a copy of the source region.
		if (__applySharedFilterPass(sourceBitmapData, sourceRect, destPoint, filter)) return;
		#end

		final filtered = filter.__needSecondBitmapData ? new BitmapData(width, height, true, 0) : this;
		var original:BitmapData = null;
		try
		{
			#if ((js && html5) || lime_cairo || openfl_flight_native_host)
			if (filter.__preserveObject)
			{
				original = new BitmapData(width, height, true, 0);
				#if (js && html5)
				original.__replaceBitmap(BitmapStorage.create(width, height, 0));
				#end
				original.copyPixels(sourceBitmapData, sourceRect, destPoint);
			}
			#end
			// Flash filters the source bitmap; OpenFL 9.5.2 filtered the receiver instead.
			var lastBitmap:BitmapData = this;

			if (Std.isOfType(filter, BlurFilter))
			{
				var blur:BlurFilter = cast filter;
				__applyBitmapBlur(filtered, sourceBitmapData, sourceRect, destPoint, blur.blurX, blur.blurY, blur.quality);
				lastBitmap = filtered;
			}
			else if (Std.isOfType(filter, BevelFilter))
			{
				var bevel:BevelFilter = cast filter;
				__applyBitmapBlur(filtered, sourceBitmapData, sourceRect, destPoint, bevel.blurX, bevel.blurY, bevel.quality);
				lastBitmap = filtered;
			}
			else if (Std.isOfType(filter, ColorMatrixFilter))
			{
				__applyOpenFLColorMatrix(filtered, sourceBitmapData, sourceRect, destPoint, cast filter);
				lastBitmap = filtered;
			}
			else if (Std.isOfType(filter, DisplacementMapFilter))
			{
				// Only the destination region changes, so the second bitmap starts as the receiver.
				if (filtered != this) filtered.copyPixels(this, rect, new Point());
				__applyDisplacement(filtered, sourceBitmapData, sourceRect, destPoint, cast filter);
				lastBitmap = filtered;
			}
			else if (Std.isOfType(filter, DropShadowFilter))
			{
				var shadow:DropShadowFilter = cast filter;
				var radians = shadow.angle * Math.PI / 180;
				var point = new Point(destPoint.x + Std.int(shadow.distance * Math.cos(radians)), destPoint.y + Std.int(shadow.distance * Math.sin(radians)));
				__applyBitmapBlur(filtered, sourceBitmapData, sourceRect, point, shadow.blurX, shadow.blurY, shadow.quality);
				__colorizeFilterBitmap(filtered, shadow.color, shadow.alpha, shadow.strength);
				lastBitmap = filtered;
			}
			else if (Std.isOfType(filter, GlowFilter))
			{
				var glow:GlowFilter = cast filter;
				__applyBitmapBlur(filtered, sourceBitmapData, sourceRect, destPoint, glow.blurX, glow.blurY, glow.quality);
				__colorizeFilterBitmap(filtered, glow.color, glow.alpha, glow.strength);
				lastBitmap = filtered;
			}
			#if (openfl_flight_native_host && (hl || cpp))
			else
			{
				lastBitmap = filter.__applyFilter(filtered, sourceBitmapData, sourceRect, destPoint);
			}
			#end

			if (original != null)
			{
				if (prepareOriginal != null) prepareOriginal(original);
				#if openfl_flight_web
				if (js.Syntax.code("typeof document !== 'undefined'")) __drawFilterOriginal(lastBitmap, original);
				else lastBitmap.draw(original, null, null);
				#elseif (openfl_flight_native_host || lime_cairo)
				__drawFilterOriginal(lastBitmap, original);
				#else
				lastBitmap.draw(original, null, null);
				#end
			}

			if (filter.__needSecondBitmapData && lastBitmap == filtered)
			{
				var bitmap = filtered.__bitmap;
				filtered.__bitmap = null;
				__replaceBitmap(bitmap);
			}
			BitmapStorage.invalidate(__bitmap);
		}
		catch (error:Dynamic)
		{
			if (original != null) original.dispose();
			if (filtered != this) filtered.dispose();
			throw error;
		}
		if (original != null) original.dispose();
		if (filtered != this) filtered.dispose();
	}

	#if (flight >= "0.6.0" && (hl || cpp || (js && flight_esm)))
	@:noCompletion private function __applySharedFilterPass(sourceBitmapData:BitmapData, sourceRect:Rectangle, destPoint:Point,
			filter:BitmapFilter):Bool
	{
		final bevel = Std.downcast(filter, BevelFilter);
		final convolution = Std.downcast(filter, ConvolutionFilter);
		final glowShadow = bevel == null && convolution == null ? openfl.display._internal.FlightCairoGlowShadow.fromFilter(filter) : null;
		if (bevel == null && convolution == null && glowShadow == null) return false;
		final work = new BitmapData(width, height, true, 0);
		try
		{
			work.copyPixels(sourceBitmapData, sourceRect, destPoint);
			if (bevel != null) new openfl.display._internal.FlightCairoBevel(bevel).apply(work, null);
			else if (convolution != null) new openfl.display._internal.FlightCairoConvolution(convolution).apply(work, width, height);
			else if (!glowShadow.apply(work, null))
			{
				// Plain outer glows and shadows keep the legacy kernel below.
				work.dispose();
				return false;
			}
		}
		catch (error:Dynamic)
		{
			work.dispose();
			throw error;
		}
		final bitmap = work.__bitmap;
		work.__bitmap = null;
		__replaceBitmap(bitmap);
		BitmapStorage.invalidate(__bitmap);
		work.dispose();
		return true;
	}
	#end

	@:noCompletion private static function __applyBitmapBlur(destination:BitmapData, source:BitmapData, sourceRect:Rectangle, destPoint:Point,
		blurX:Float, blurY:Float, quality:Int):Void
	{
		final left = Math.max(0, sourceRect.x);
		final top = Math.max(0, sourceRect.y);
		final clippedX = Math.min(0, destPoint.x);
		final clippedY = Math.min(0, destPoint.y);
		final x = Math.ceil(left - clippedX);
		final y = Math.ceil(top - clippedY);
		final dx = Math.ceil(Math.max(0, destPoint.x));
		final dy = Math.ceil(Math.max(0, destPoint.y));
		final right = Math.min(sourceRect.right, source.width);
		final bottom = Math.min(sourceRect.bottom, source.height);
		final copyWidth = Std.int(Math.min(right - left, destination.width - destPoint.x) + clippedX);
		final copyHeight = Std.int(Math.min(bottom - top, destination.height - destPoint.y) + clippedY);
		if (copyWidth <= 0 || copyHeight <= 0) return;

		// Lime's full-image native copy preserves the raw premultiplied bytes during blur.
		final rawCopy = #if (js && html5) false #else x == 0 && y == 0 && dx == 0 && dy == 0 && copyWidth == source.width
			&& copyHeight == source.height && copyWidth == destination.width && copyHeight == destination.height #end;
		#if openfl_flight_native_host
		final convertToStraight = !rawCopy && BitmapStorage.isPremultiplied(source.__bitmap);
		#end
		final pixels = [for (_ in 0...destination.width * destination.height) 0];
		for (row in 0...copyHeight)
		{
			for (column in 0...copyWidth)
			{
				#if openfl_flight_native_host
				final pixel = BitmapStorage.read(source.__bitmap, x + column, y + row);
				pixels[(dy + row) * destination.width + dx + column] = convertToStraight ? __unpremultiplyFilterCopy(pixel) : pixel;
				#else
				pixels[(dy + row) * destination.width + dx + column] = rawCopy ? BitmapStorage.read(source.__bitmap, x + column, y + row)
					: __premultiplyFilterCopy(__argbToFlight(source.getPixel32(x + column, y + row), false));
				#end
			}
		}

		// As Lime 8.4.0's gaussianBlur, the clipped copy rectangle is blurred as an image of its own where it
		// lands (Lime 8.3.2 blurred the buffer's first copyWidth * copyHeight pixels instead)
		final part = [for (row in 0...copyHeight) for (column in 0...copyWidth) pixels[(dy + row) * destination.width + dx + column]];
		BitmapFilterBlur.apply(part, copyWidth, copyHeight, blurX, blurY, quality);
		for (row in 0...copyHeight)
		{
			for (column in 0...copyWidth)
			{
				pixels[(dy + row) * destination.width + dx + column] = part[row * copyWidth + column];
			}
		}
		#if (js && html5)
		destination.__replaceBitmap(BitmapStorage.create(destination.width, destination.height, 0));
		#end
		for (row in 0...destination.height)
		{
			for (column in 0...destination.width)
			{
				__writeFilterPixel(destination, column, row, pixels[row * destination.width + column]);
			}
		}
	}

	#if !openfl_flight_native_host
	// Lime 8.4.0's gaussianBlur blurs the colors premultiplied, rounded to the nearest value, and the blur's last
	// pass unmultiplies them (Lime 8.3.2 blurred the straight colors)
	private static function __premultiplyFilterCopy(pixel:Int):Int
	{
		final alpha = pixel & 0xFF;
		if (alpha == 0xFF) return pixel;
		if (alpha == 0) return 0;
		final red = Math.round((pixel >>> 24) * alpha / 255);
		final green = Math.round((pixel >>> 16 & 0xFF) * alpha / 255);
		final blue = Math.round((pixel >>> 8 & 0xFF) * alpha / 255);
		return (red << 24) | (green << 16) | (blue << 8) | alpha;
	}
	#end

	#if openfl_flight_native_host
	private static function __unpremultiplyFilterCopy(pixel:Int):Int
	{
		final alpha = pixel & 0xFF;
		if (alpha == 0) return 0;
		if (alpha == 0xFF) return pixel;

		// Native Lime copies into the blur's straight-alpha buffer with integer truncation.
		final red = Std.int(Math.min(255, (pixel >>> 24) * 255 / alpha));
		final green = Std.int(Math.min(255, (pixel >>> 16 & 0xFF) * 255 / alpha));
		final blue = Std.int(Math.min(255, (pixel >>> 8 & 0xFF) * 255 / alpha));
		return (red << 24) | (green << 16) | (blue << 8) | alpha;
	}
	#end

	#if openfl_flight_web
	private static function __drawFilterOriginal(destination:BitmapData, original:BitmapData):Void
	{
		if (destination.width == 0 || destination.height == 0) return;
		final canvas = Browser.document.createCanvasElement();
		final source = Browser.document.createCanvasElement();
		canvas.width = source.width = destination.width;
		canvas.height = source.height = destination.height;
		final targetContext = canvas.getContext2d();
		final sourceContext = source.getContext2d();
		final result = targetContext.createImageData(canvas.width, canvas.height);
		final preserved = sourceContext.createImageData(source.width, source.height);
		final argbShifts = [16, 8, 0, 24];
		for (y in 0...canvas.height)
		{
			for (x in 0...canvas.width)
			{
				final offset = (y * canvas.width + x) * 4;
				final filteredPixel = destination.getPixel32(x, y);
				final originalPixel = original.getPixel32(x, y);
				for (component in 0...4)
				{
					final shift = argbShifts[component];
					result.data[offset + component] = (filteredPixel >>> shift) & 0xFF;
					preserved.data[offset + component] = (originalPixel >>> shift) & 0xFF;
				}
			}
		}
		targetContext.putImageData(result, 0, 0);
		sourceContext.putImageData(preserved, 0, 0);
		targetContext.drawImage(source, 0, 0);
		final composed = targetContext.getImageData(0, 0, canvas.width, canvas.height).data;
		FlightBitmap.writeBitmapPixels(FlightBitmap.createBitmapRegion(destination.__bitmap), cast composed);
	}
#elseif (openfl_flight_native_host || lime_cairo)
	private static function __drawFilterOriginal(destination:BitmapData, original:BitmapData):Void
	{
		for (y in 0...destination.height)
		{
			for (x in 0...destination.width)
			{
				final source = BitmapStorage.read(original.__bitmap, x, y);
				final background = BitmapStorage.read(destination.__bitmap, x, y);
				final inverseAlpha = 255 - (source & 0xFF);
				final red = (source >>> 24) + Std.int(Math.round((background >>> 24) * inverseAlpha / 255));
				final green = (source >>> 16 & 0xFF) + Std.int(Math.round((background >>> 16 & 0xFF) * inverseAlpha / 255));
				final blue = (source >>> 8 & 0xFF) + Std.int(Math.round((background >>> 8 & 0xFF) * inverseAlpha / 255));
				final alpha = (source & 0xFF) + Std.int(Math.round((background & 0xFF) * inverseAlpha / 255));
				BitmapStorage.write(destination.__bitmap, x, y, (red << 24) | (green << 16) | (blue << 8) | alpha);
			}
		}
	}
	#end

	private static function __writeFilterPixel(destination:BitmapData, x:Int, y:Int, pixel:Int):Void
	{
		#if (openfl_flight_native_host || (lime_cffi && !js))
		BitmapStorage.write(destination.__bitmap, x, y, __premultiplyNativePixel(pixel));
		#else
		destination.setPixel32(x, y, __flightToArgb(pixel, false));
		#end
	}

	@:noCompletion private static function __applyOpenFLColorMatrix(destination:BitmapData, source:BitmapData, sourceRect:Rectangle, destPoint:Point,
		filter:ColorMatrixFilter):Void
	{
		var matrix = filter.matrix;
		var offsetX = Std.int(destPoint.x - sourceRect.x);
		var offsetY = Std.int(destPoint.y - sourceRect.y);
		var sourceSize = source.width * source.height;
		var destinationSize = destination.width * destination.height;
		var premultiplied = BitmapStorage.isPremultiplied(destination.__bitmap);
		for (row in Std.int(sourceRect.y)...Std.int(sourceRect.height))
		{
			for (column in Std.int(sourceRect.x)...Std.int(sourceRect.width))
			{
				// OpenFL uses linear offsets with the destination translations swapped.
				var index = (row + offsetX) * destination.width + column + offsetY;
				if (index < 0 || index >= destinationSize) continue;
				var input = row * source.width + column;
				var color = input < 0 || input >= sourceSize ? 0 : source.getPixel32(input % source.width, Std.int(input / source.width));
				var alpha = (color >>> 24) & 0xFF;
				var transformed = 0;
				if (alpha != 0)
				{
					var red = (color >>> 16) & 0xFF;
					var green = (color >>> 8) & 0xFF;
					var blue = color & 0xFF;
					transformed = (__colorMatrixComponent(matrix, 15, red, green, blue, alpha) << 24)
						| (__colorMatrixComponent(matrix, 0, red, green, blue, alpha) << 16)
						| (__colorMatrixComponent(matrix, 5, red, green, blue, alpha) << 8)
						| __colorMatrixComponent(matrix, 10, red, green, blue, alpha);
				}
				BitmapStorage.write(destination.__bitmap, index % destination.width, Std.int(index / destination.width),
					__argbToFlight(transformed, premultiplied));
			}
		}
	}

	@:noCompletion private static function __applyDisplacement(destination:BitmapData, source:BitmapData, sourceRect:Rectangle,
			destPoint:Point, filter:DisplacementMapFilter):Void
	{
		final map = filter.mapBitmap;
		final point = filter.mapPoint;
		if (map == null || point == null) throw new Error("Displacement requires a map bitmap and map point.");
		if (map.width <= 0 || map.height <= 0) return;

		// Flash filters the source region and writes only the matching region at destPoint; OpenFL 9.5.2 filtered
		// the whole receiver and ignored both. Each side is clipped to its bitmap, keeping the two regions aligned.
		var left = Std.int(sourceRect.x);
		var top = Std.int(sourceRect.y);
		var targetX = Std.int(destPoint.x);
		var targetY = Std.int(destPoint.y);
		var right = Std.int(Math.min(source.width, left + Std.int(sourceRect.width)));
		var bottom = Std.int(Math.min(source.height, top + Std.int(sourceRect.height)));
		final clipLeft = Std.int(Math.max(Math.max(0, -left), -targetX));
		final clipTop = Std.int(Math.max(Math.max(0, -top), -targetY));
		left += clipLeft;
		top += clipTop;
		targetX += clipLeft;
		targetY += clipTop;
		right = Std.int(Math.min(right, left + destination.width - targetX));
		bottom = Std.int(Math.min(bottom, top + destination.height - targetY));
		final width = right - left;
		final height = bottom - top;
		if (width <= 0 || height <= 0) return;

		final smooth = filter.__smooth;
		final mapX = point.x / map.width;
		final mapY = point.y / map.height;
		final wholeMapX = Std.int(mapX);
		final wholeMapY = Std.int(mapY);
		// Lime's smooth path samples the map with the filtered image's stride.
		final mapStride = smooth ? width : map.width;
		final scaleX = filter.scaleX / map.width;
		final scaleY = filter.scaleY / map.height;
		final xRed = filter.componentX == BitmapDataChannel.RED ? scaleX : 0.0;
		final xGreen = filter.componentX == BitmapDataChannel.GREEN ? scaleX : 0.0;
		final yRed = filter.componentY == BitmapDataChannel.RED ? scaleY : 0.0;
		final yGreen = filter.componentY == BitmapDataChannel.GREEN ? scaleY : 0.0;
		final premultiplied = BitmapStorage.isPremultiplied(destination.__bitmap);
		final edgeMode = @:privateAccess DisplacementMapFilter.__edgeMode(filter.mode);
		final edgeAlpha = Math.isNaN(filter.alpha) ? 0.0 : Math.max(0, Math.min(1, filter.alpha));
		final edgeColor = (Math.round(edgeAlpha * 255) << 24) | (filter.color & 0xFFFFFF);
		// The full-bitmap region at the origin is the guarded 9.5.2 case and reads the source in place.
		final region = left == 0 && top == 0 && width == source.width && height == source.height ? source : __displacementRegion(source, left, top,
			width, height);
		for (y in 0...height)
		{
			for (x in 0...width)
			{
				final mapIndex = (y - wholeMapY) * mapStride + x - wholeMapX;
				final color = __sampleDisplacement(map, mapIndex, mapStride, mapX - wholeMapX, mapY - wholeMapY, smooth);
				final alpha = (color >>> 24) / 255.0;
				final red = ((color >>> 16 & 255) - 128) / 255.0 * alpha;
				final green = ((color >>> 8 & 255) - 128) / 255.0 * alpha;
				final dx = (red * xRed + green * yRed) * width;
				final dy = (red * xGreen + green * yGreen) * height;
				final wholeX = Math.floor(dx);
				final wholeY = Math.floor(dy);
				// Flash's edge modes apply where the displaced position leaves the filtered image.
				final sample = __sampleDisplacementSource(region, width, height, x, y, Std.int(wholeX), Std.int(wholeY), dx - wholeX,
					dy - wholeY, smooth, edgeMode, edgeColor);
				BitmapStorage.write(destination.__bitmap, targetX + x, targetY + y, __argbToFlight(sample, premultiplied));
			}
		}
		if (region != source) region.dispose();
	}

	/**
		A displaced source sample with Flash's edge modes (WRAP 0, CLAMP 1, IGNORE 2, COLOR 3). WRAP and CLAMP address every
		tap that way. IGNORE keeps the undisplaced pixel and COLOR substitutes color and alpha when the displaced position is
		outside the image; a smooth neighbour tap past the edge then repeats the edge.
	**/
	@:noCompletion private static function __sampleDisplacementSource(bitmap:BitmapData, width:Int, height:Int, x:Int, y:Int, offsetX:Int,
			offsetY:Int, fractionX:Float, fractionY:Float, smooth:Bool, mode:Int, color:Int):Int
	{
		final sourceX = x + offsetX;
		final sourceY = y + offsetY;
		if (sourceX < 0 || sourceY < 0 || sourceX >= width || sourceY >= height)
		{
			if (mode == 2) return bitmap.getPixel32(x, y);
			if (mode == 3) return color;
		}
		inline function tap(column:Int, row:Int):Int
		{
			if (mode == 0)
			{
				column = (column % width + width) % width;
				row = (row % height + height) % height;
			}
			else
			{
				column = column < 0 ? 0 : column >= width ? width - 1 : column;
				row = row < 0 ? 0 : row >= height ? height - 1 : row;
			}
			return bitmap.getPixel32(column, row);
		}
		final first = tap(sourceX, sourceY);
		if (!smooth || (fractionX == 0 && fractionY == 0)) return first;
		final top = __lerpDisplacementPixel(first, tap(sourceX + 1, sourceY), fractionX);
		final bottom = __lerpDisplacementPixel(tap(sourceX, sourceY + 1), tap(sourceX + 1, sourceY + 1), fractionX);
		return __lerpDisplacementPixel(top, bottom, fractionY);
	}

	/** The source region as its own bitmap, so the kernel's addressing stays inside the filtered image. **/
	@:noCompletion private static function __displacementRegion(source:BitmapData, left:Int, top:Int, width:Int, height:Int):BitmapData
	{
		final region = new BitmapData(width, height, true, 0);
		region.copyPixels(source, new Rectangle(left, top, width, height), new Point());
		return region;
	}

	@:noCompletion private static function __sampleDisplacement(bitmap:BitmapData, index:Int, stride:Int, x:Float, y:Float,
			smooth:Bool):Int
	{
		final first = __readDisplacementPixel(bitmap, index);
		if (!smooth || (x == 0 && y == 0)) return first;
		final top = __lerpDisplacementPixel(first, __readDisplacementPixel(bitmap, index + 1), x);
		final bottom = __lerpDisplacementPixel(__readDisplacementPixel(bitmap, index + stride),
			__readDisplacementPixel(bitmap, index + stride + 1), x);
		return __lerpDisplacementPixel(top, bottom, y);
	}

	@:noCompletion private static inline function __readDisplacementPixel(bitmap:BitmapData, index:Int):Int
	{
		// Retain the reference's linear addressing while bounding every read.
		if (index < 0 || index >= bitmap.width * bitmap.height) return 0;
		return bitmap.getPixel32(index % bitmap.width, Std.int(index / bitmap.width));
	}

	@:noCompletion private static function __lerpDisplacementPixel(first:Int, second:Int, amount:Float):Int
	{
		var color = 0;
		for (channel in 0...4)
		{
			final shift = channel * 8;
			final a = (first >>> shift) & 255;
			final b = (second >>> shift) & 255;
			final value = Math.floor((1 - amount) * a + amount * b) & 255;
			color |= value << shift;
		}
		return color;
	}

	@:noCompletion private static inline function __bitmapChannel(pixel:Int, channel:Int):Int
	{
		return switch (channel)
		{
			case BitmapDataChannel.RED: (pixel >>> 16) & 0xFF;
			case BitmapDataChannel.GREEN: (pixel >>> 8) & 0xFF;
			case BitmapDataChannel.BLUE: pixel & 0xFF;
			case BitmapDataChannel.ALPHA: (pixel >>> 24) & 0xFF;
			default: -1;
		};
	}

	// As in Flash, the blurred alpha is multiplied by the filter's strength and clamped, then by its alpha
	@:noCompletion private static function __colorizeFilterBitmap(bitmap:BitmapData, color:Int, alpha:Float, strength:Float = 1):Void
	{
		var rgb = color & 0xFFFFFF;
		for (y in 0...bitmap.height)
		{
			for (x in 0...bitmap.width)
			{
				var sourceAlpha = BitmapStorage.read(bitmap.__bitmap, x, y) & 0xFF;
				var strengthened = Math.max(0, Math.min(255, sourceAlpha * strength));
				var opacity = Std.int(Math.max(0, Math.min(255, Math.floor(strengthened * alpha))));
				__writeFilterPixel(bitmap, x, y, (rgb << 8) | opacity);
			}
		}
	}

	public function clone():BitmapData
	{
		if (!readable || __bitmap == null) return null;
		var result = new BitmapData(0, 0, transparent, 0);
		result.width = width;
		result.height = height;
		result.rect = rect.clone();
		result.__replaceBitmap(BitmapStorage.clone(__bitmap));
		return result;
	}

	public function colorTransform(rect:Rectangle, colorTransform:ColorTransform):Void
	{
		if (!readable || __bitmap == null || rect == null || colorTransform == null) return;
		var clipped = __clipRectangle(rect);
		if (clipped == null) return;

		final regionWidth = Std.int(clipped.width);
		final regionHeight = Std.int(clipped.height);
		#if ((hl || cpp) && flight >= "0.6.0" && !openfl_native_color_transform)
		// The scale-bias rule on the premultiplied bytes, through one table per straight channel and a shared
		// unpremultiply table: the same pixels as Flight's scale-bias, and faster than it compiled (hxcpp,
		// HashLink/C). -D openfl_native_color_transform keeps Flight's path for A/B measurement.
		__colorTransformPremultiplied(clipped, regionWidth, regionHeight, colorTransform);
		return;
		#end
		final source = __toStraightBitmap(this, Std.int(clipped.x), Std.int(clipped.y), regionWidth, regionHeight);
		#if (js && flight_esm && flight >= "0.6.0")
		// Lime's byte tables floor the transformed channels on HTML5.
		final red = __colorTransformTable(colorTransform.redMultiplier, colorTransform.redOffset);
		final green = __colorTransformTable(colorTransform.greenMultiplier, colorTransform.greenOffset);
		final blue = __colorTransformTable(colorTransform.blueMultiplier, colorTransform.blueOffset);
		final alpha = __colorTransformTable(colorTransform.alphaMultiplier, colorTransform.alphaOffset);
		alpha[0] = 0;
		final pixels = source.data;
		for (pixel in 0...regionWidth * regionHeight)
		{
			final offset = pixel * 4;
			pixels[offset] = red[pixels[offset]];
			pixels[offset + 1] = green[pixels[offset + 1]];
			pixels[offset + 2] = blue[pixels[offset + 2]];
			pixels[offset + 3] = alpha[pixels[offset + 3]];
		}
		__writeStraightRegion(source, clipped, new Point());
		BitmapStorage.dispose(source);
		#else
		final destination = BitmapStorage.create(regionWidth, regionHeight, 0);

		FlightBitmap.applyBitmapColorScaleBias(FlightBitmap.createBitmapRegion(destination, 0, 0, regionWidth, regionHeight),
			FlightBitmap.createBitmapRegion(source, 0, 0, regionWidth, regionHeight), {
			redScale: colorTransform.redMultiplier,
			greenScale: colorTransform.greenMultiplier,
			blueScale: colorTransform.blueMultiplier,
			alphaScale: colorTransform.alphaMultiplier,
			redBias: colorTransform.redOffset / 255,
			greenBias: colorTransform.greenOffset / 255,
			blueBias: colorTransform.blueOffset / 255,
			alphaBias: colorTransform.alphaOffset / 255
		});

		__writeStraightRegion(destination, clipped, new Point());
		BitmapStorage.dispose(source);
		BitmapStorage.dispose(destination);
		#end
	}

	#if ((hl || cpp) && flight >= "0.6.0" && !openfl_native_color_transform)
	@:noCompletion private static var __unpremultiplyTable:haxe.io.Bytes;

	@:noCompletion private function __colorTransformPremultiplied(clipped:Rectangle, regionWidth:Int, regionHeight:Int,
			colorTransform:ColorTransform):Void
	{
		#if (openfl_flight_native_host && flight >= "0.6.0")
		if (FlightBitmap.tryColorTransform(FlightBitmap.createBitmapRegion(__bitmap, clipped.x, clipped.y, regionWidth, regionHeight), [
			colorTransform.redMultiplier, colorTransform.greenMultiplier, colorTransform.blueMultiplier, colorTransform.alphaMultiplier,
			colorTransform.redOffset, colorTransform.greenOffset, colorTransform.blueOffset, colorTransform.alphaOffset
		]))
			return;
		#end
		inline function table(multiplier:Float, offset:Float):haxe.io.Bytes
		{
			final values = haxe.io.Bytes.alloc(256);
			for (value in 0...256) values.set(value, Std.int(Math.max(0, Math.min(255, Math.round(value * multiplier + offset)))));
			return values;
		}
		if (__unpremultiplyTable == null)
		{
			// Row a, column v: channel v of a pixel with alpha a, unpremultiplied. Row 0 stays 0.
			final unpremultiply = haxe.io.Bytes.alloc(65536);
			for (a in 1...255) for (v in 0...256) unpremultiply.set((a << 8) | v, __unpremultiplyComponent(v, a));
			for (v in 0...256) unpremultiply.set((255 << 8) | v, v);
			__unpremultiplyTable = unpremultiply;
		}
		final unpremultiply = __unpremultiplyTable;
		final red = table(colorTransform.redMultiplier, colorTransform.redOffset);
		final green = table(colorTransform.greenMultiplier, colorTransform.greenOffset);
		final blue = table(colorTransform.blueMultiplier, colorTransform.blueOffset);
		final alpha = table(colorTransform.alphaMultiplier, colorTransform.alphaOffset);
		final bytes = BitmapStorage.readRegion(__bitmap, Std.int(clipped.x), Std.int(clipped.y), regionWidth, regionHeight);
		var at = 0;
		final end = regionWidth * regionHeight * 4;
		while (at < end)
		{
			final a = bytes.get(at + 3);
			final row = a << 8;
			final na = alpha.get(a);
			var r = red.get(unpremultiply.get(row | bytes.get(at)));
			var g = green.get(unpremultiply.get(row | bytes.get(at + 1)));
			var b = blue.get(unpremultiply.get(row | bytes.get(at + 2)));
			if (na == 0) r = g = b = 0;
			else if (na != 255)
			{
				r = lime._internal.flight.PixelAlpha.multiply(r, na);
				g = lime._internal.flight.PixelAlpha.multiply(g, na);
				b = lime._internal.flight.PixelAlpha.multiply(b, na);
			}
			bytes.set(at, r);
			bytes.set(at + 1, g);
			bytes.set(at + 2, b);
			bytes.set(at + 3, na);
			at += 4;
		}
		BitmapStorage.writeRegion(__bitmap, clipped, bytes);
	}
	#end

	#if (js && flight_esm && flight >= "0.6.0")
	private static function __colorTransformTable(multiplier:Float, offset:Float):Array<Int>
	{
		return [for (value in 0...256) Std.int(Math.max(0, Math.min(255, Math.floor(value * multiplier + offset))))];
	}
	#end

	public function compare(otherBitmapData:BitmapData):Dynamic
	{
		if (otherBitmapData == this) return 0;
		if (otherBitmapData == null) return -1;
		if (!readable || !otherBitmapData.readable || __bitmap == null || otherBitmapData.__bitmap == null) return -2;
		if (width != otherBitmapData.width) return -3;
		if (height != otherBitmapData.height) return -4;

		var source = __toStraightBitmap(this);
		var other = __toStraightBitmap(otherBitmapData);
		#if (flight >= "0.6.0" && (hl || cpp))
		final equal = FlightBitmap.equalBitmaps(source, other);
		BitmapStorage.dispose(source);
		BitmapStorage.dispose(other);
		if (equal) return 0;
		#else
		if (FlightBitmap.compareBitmap(source, other) == null) return 0;
		#end

		var result = new BitmapData(width, height, transparent || otherBitmapData.transparent, 0);
		for (y in 0...height)
		{
			for (x in 0...width)
			{
				var sourcePixel = getPixel32(x, y);
				var otherPixel = otherBitmapData.getPixel32(x, y);
				if (sourcePixel == otherPixel) continue;

				var red = Std.int(Math.abs(((sourcePixel >>> 16) & 0xFF) - ((otherPixel >>> 16) & 0xFF)));
				var green = Std.int(Math.abs(((sourcePixel >>> 8) & 0xFF) - ((otherPixel >>> 8) & 0xFF)));
				var blue = Std.int(Math.abs((sourcePixel & 0xFF) - (otherPixel & 0xFF)));
				if (red == 0 && green == 0 && blue == 0)
				{
					var alpha = ((sourcePixel >>> 24) & 0xFF) - ((otherPixel >>> 24) & 0xFF);
					result.setPixel32(x, y, (alpha << 24) | 0xFFFFFF);
				}
				else
				{
					result.setPixel32(x, y, 0xFF000000 | (red << 16) | (green << 8) | blue);
				}
			}
		}
		return result;
	}

	public function copyChannel(sourceBitmapData:BitmapData, sourceRect:Rectangle, destPoint:Point, sourceChannel:BitmapDataChannel,
			destChannel:BitmapDataChannel):Void
	{
		if (!readable || __bitmap == null || sourceBitmapData == null || !sourceBitmapData.readable || sourceBitmapData.__bitmap == null
			|| sourceRect == null || destPoint == null) return;
		var regionWidth = Std.int(Math.max(0, sourceRect.width));
		var regionHeight = Std.int(Math.max(0, sourceRect.height));
		if (regionWidth == 0 || regionHeight == 0) return;
		var sourceBitmap = __toStraightBitmap(sourceBitmapData);
		var source = FlightBitmap.createBitmapRegion(sourceBitmap, Std.int(sourceRect.x), Std.int(sourceRect.y), regionWidth,
			regionHeight);
		var destinationBitmap = __toStraightBitmap(this);
		var destination = FlightBitmap.createBitmapRegion(destinationBitmap, Std.int(destPoint.x), Std.int(destPoint.y), regionWidth, regionHeight);
		FlightBitmap.copyBitmapChannel(destination, __flightChannel(destChannel), source, __flightChannel(sourceChannel));
		__writeStraightRegion(destinationBitmap, new Rectangle(destPoint.x, destPoint.y, regionWidth, regionHeight));
		BitmapStorage.dispose(sourceBitmap);
		BitmapStorage.dispose(destinationBitmap);
	}

	public function copyPixels(sourceBitmapData:BitmapData, sourceRect:Rectangle, destPoint:Point, alphaBitmapData:BitmapData = null, alphaPoint:Point = null,
			mergeAlpha:Bool = false):Void
	{
		if (!readable || __bitmap == null || sourceBitmapData == null || !sourceBitmapData.readable || sourceBitmapData.__bitmap == null
			|| sourceRect == null || destPoint == null) return;
		final clipX = Math.min(0, destPoint.x);
		final clipY = Math.min(0, destPoint.y);
		final left = Math.max(0, sourceRect.x);
		final top = Math.max(0, sourceRect.y);
		// Rectangle.right and bottom, without a native call per edge
		final sourceRight = Math.min(sourceRect.x + sourceRect.width, sourceBitmapData.width);
		final sourceBottom = Math.min(sourceRect.y + sourceRect.height, sourceBitmapData.height);
		final copyWidth = Math.min(sourceRight - left, width - destPoint.x) + clipX;
		final copyHeight = Math.min(sourceBottom - top, height - destPoint.y) + clipY;
		if (!(copyWidth >= 1 && copyHeight >= 1)) return;

		final overlap = sourceBitmapData == this && Math.max(0, destPoint.x) < left - clipX + copyWidth
			&& Math.max(0, destPoint.y) < top - clipY + copyHeight;
		final sameMask = alphaBitmapData == sourceBitmapData && !overlap && (alphaPoint == null || (alphaPoint.x == 0 && alphaPoint.y == 0));
		final hasMask = !sameMask && alphaBitmapData != null && alphaBitmapData.readable && alphaBitmapData.__bitmap != null;
		final useMask = hasMask && alphaBitmapData.transparent;
		final roundOrigin = #if (js && html5) useMask ? Math.ceil : Math.floor #else Math.ceil #end;
		final sourceX = roundOrigin(left - clipX);
		final sourceY = roundOrigin(top - clipY);
		final destinationX = roundOrigin(Math.max(0, destPoint.x));
		final destinationY = roundOrigin(Math.max(0, destPoint.y));
		var regionWidth = Std.int(Math.min(Math.floor(copyWidth), Math.min(sourceBitmapData.width - sourceX, width - destinationX)));
		var regionHeight = Std.int(Math.min(Math.floor(copyHeight), Math.min(sourceBitmapData.height - sourceY, height - destinationY)));
		final alphaX = useMask ? Math.ceil(Math.max(0, sourceX + (alphaPoint == null ? 0 : alphaPoint.x))) : 0;
		final alphaY = useMask ? Math.ceil(Math.max(0, sourceY + (alphaPoint == null ? 0 : alphaPoint.y))) : 0;
		if (useMask)
		{
			regionWidth = Std.int(Math.min(regionWidth, alphaBitmapData.width - alphaX));
			regionHeight = Std.int(Math.min(regionHeight, alphaBitmapData.height - alphaY));
		}
		if (regionWidth <= 0 || regionHeight <= 0) return;

		// Lime's full-image data copy transfers the stored bytes directly, as Lime 8.4.0 does only when that keeps an
		// opaque image opaque: a transparent source into an opaque bitmap takes the general path
		final wholeImage = !hasMask && (alphaPoint == null || sameMask) && left == 0 && top == 0 && destPoint.x == 0 && destPoint.y == 0
			&& copyWidth == width && copyHeight == height && width == sourceBitmapData.width && height == sourceBitmapData.height
			&& (transparent || !sourceBitmapData.transparent);
		final composite = mergeAlpha || (!transparent && !wholeImage && (useMask || sourceBitmapData.transparent));
		if (!composite && !useMask
			&& BitmapStorage.isPremultiplied(__bitmap) == BitmapStorage.isPremultiplied(sourceBitmapData.__bitmap))
		{
			var sourceHandle = overlap ? BitmapStorage.clone(sourceBitmapData.__bitmap) : sourceBitmapData.__bitmap;
			var source = FlightBitmap.createBitmapRegion(sourceHandle, sourceX, sourceY, regionWidth, regionHeight);
			var destination = FlightBitmap.createBitmapRegion(__bitmap, destinationX, destinationY, regionWidth, regionHeight);
			FlightBitmap.copyBitmapPixels(destination, source, false);
			if (overlap) BitmapStorage.dispose(sourceHandle);
			return;
		}
		#if (flight >= "0.6.0" && (hl || cpp))
		if (composite && !useMask)
		{
			final source = FlightBitmap.createBitmapRegion(sourceBitmapData.__bitmap, sourceX, sourceY, regionWidth, regionHeight);
			final destination = FlightBitmap.createBitmapRegion(__bitmap, destinationX, destinationY, regionWidth, regionHeight);
			if (FlightBitmap.tryCompositePremultipliedBitmapPixels(destination, source, !transparent)) return;
		}
		#end

		var sourceBitmap = __toStraightBitmap(sourceBitmapData, sourceX, sourceY, regionWidth, regionHeight);
		if (useMask)
		{
			#if (flight >= "0.6.0" && (hl || cpp || (js && flight_esm)))
			// Flight rounds alpha times mask alpha to the nearest byte, as Math.round does: a product over 255 is never a half.
			BitmapStorage.combineAlphaMask(sourceBitmap, alphaBitmapData.__bitmap, alphaX, alphaY, regionWidth, regionHeight);
			#else
			for (y in 0...regionHeight)
			{
				for (x in 0...regionWidth)
				{
					final sourcePixel = BitmapStorage.read(sourceBitmap, x, y);
					final maskAlpha = alphaBitmapData.getPixel32(alphaX + x, alphaY + y) >>> 24;
					final combinedAlpha = Math.round((sourcePixel & 0xFF) * maskAlpha / 255);
					BitmapStorage.write(sourceBitmap, x, y, (sourcePixel & 0xFFFFFF00) | combinedAlpha);
				}
			}
			#end
		}

		final destinationRect = new Rectangle(destinationX, destinationY, regionWidth, regionHeight);
		if (!composite)
		{
			__writeStraightRegion(sourceBitmap, destinationRect, new Point());
			BitmapStorage.dispose(sourceBitmap);
			return;
		}

		var destinationBitmap = __toStraightBitmap(this, destinationX, destinationY, regionWidth, regionHeight);
		var source = FlightBitmap.createBitmapRegion(sourceBitmap);
		var destination = FlightBitmap.createBitmapRegion(destinationBitmap);
		FlightBitmap.copyBitmapPixels(destination, source, true);
		__writeStraightRegion(destinationBitmap, destinationRect, new Point());
		BitmapStorage.dispose(sourceBitmap);
		BitmapStorage.dispose(destinationBitmap);
	}

	public function dispose():Void
	{
		if (__indexBuffer != null) __indexBuffer.dispose();
		if (__vertexBuffer != null) __vertexBuffer.dispose();
		__indexBuffer = null;
		__indexBufferContext = null;
		__indexBufferGrid = null;
		__vertexBuffer = null;
		__vertexBufferContext = null;
		__vertexBufferGrid = null;
		#if lime
		__image = null;
		#end
		__releaseCairoView();
		__replaceBitmap(null);
		__texture = null;
		width = 0;
		height = 0;
		rect = null;
		__isValid = false;
		readable = false;
		for (bitmap in __bitmapUsers.copy()) bitmap.__syncBitmapData();
	}

	@:beta public function disposeImage():Void
	{
		#if lime
		__image = null;
		#end
		readable = false;
	}

	@:noCompletion private inline function __releaseCairoView():Void
	{
		#if (lime && lime_cairo && flight >= "0.6.0" && (hl || cpp))
		if (__cairoView != null) __cairoView.detach();
		__cairoView = null;
		#end
	}

	public function draw(source:IBitmapDrawable, matrix:Matrix = null, colorTransform:ColorTransform = null, blendMode:BlendMode = null,
			clipRect:Rectangle = null, smoothing:Bool = false):Void
	{
		if (!readable || __bitmap == null || source == null) return;
		// A clipping layer from the parent's timeline belongs to the parent, which is not drawn.
		var clippingLayer:DisplayObject = null;
		var clipped:DisplayObject = Std.isOfType(source, DisplayObject) ? cast source : null;
		if (clipped != null && clipped.__hasClippingLayer)
		{
			clippingLayer = clipped.__mask;
			clipped.mask = null;
		}
		if (clippingLayer == null)
		{
			__drawSource(source, matrix, colorTransform, blendMode, clipRect, smoothing);
			return;
		}
		try
		{
			__drawSource(source, matrix, colorTransform, blendMode, clipRect, smoothing);
		}
		catch (error:haxe.Exception)
		{
			clipped.mask = clippingLayer;
			throw error;
		}
		clipped.mask = clippingLayer;
	}

	@:noCompletion private function __drawSource(source:IBitmapDrawable, matrix:Matrix, colorTransform:ColorTransform, blendMode:BlendMode,
			clipRect:Rectangle, smoothing:Bool):Void
	{
		var sourceBitmapData:BitmapData;
		var bitmapMatrix = matrix;
		var ownsSourceBitmap = false;
		if (Std.isOfType(source, BitmapData))
		{
			sourceBitmapData = cast source;
		}
		else if (Std.isOfType(source, DisplayObject))
		{
			#if (openfl_flight_native_host && (hl || cpp) && !openfl_portable_draw)
			if (openfl.display._internal.FlightCairoBitmapDraw.draw(this, cast source, matrix, colorTransform, blendMode, clipRect, smoothing))
				return;
			#end
			#if (flight >= "0.6.0" && (hl || cpp || (js && flight_esm)))
			// The portable path draws the trees it accepts exactly. Without a scene renderer, unsupported content
			// leaves the bitmap unchanged rather than drawing part of the tree. In the browser, the scene renderer
			// captures what the portable path refuses.
			final portableOnly = __usePortableDraw();
			var portablePixels:haxe.io.Bytes = null;
			if (portableOnly || __portableDrawFirst())
			{
				if (colorTransform == null && (blendMode == null || blendMode == OpenFLBlendMode.NORMAL))
				{
					if (openfl.display._internal.PortableBitmapDraw.draw(this, cast source, matrix, clipRect, smoothing) || portableOnly) return;
				}
				else
				{
					portablePixels = haxe.io.Bytes.alloc(width * height * 4);
					if (!openfl.display._internal.PortableBitmapDraw.render(portablePixels, width, height, cast source, matrix, null, smoothing))
					{
						if (portableOnly) return;
						portablePixels = null;
					}
				}
			}
			if (portablePixels != null)
			{
				sourceBitmapData = new BitmapData(width, height, true, 0);
				openfl.display._internal.FlightCairoFilterPixels.write(sourceBitmapData, portablePixels);
			}
			else
			#end
			sourceBitmapData = __drawDisplayObject(cast source, matrix, smoothing);
			ownsSourceBitmap = true;
			bitmapMatrix = null;
		}
		else
		{
			return;
		}
		if (sourceBitmapData == null || !sourceBitmapData.readable || sourceBitmapData.__bitmap == null) return;
		var clipped = clipRect == null ? rect : __clipRectangle(clipRect);
		if (clipped == null)
		{
			if (ownsSourceBitmap) sourceBitmapData.dispose();
			return;
		}
		var raster = new Rectangle(0, 0, width, height);
		#if (flight >= "0.6.0" && (hl || cpp))
		if (!ownsSourceBitmap && colorTransform == null && __drawTranslatedBitmap(sourceBitmapData, bitmapMatrix, blendMode, clipped)) return;
		final translated = bitmapMatrix == null || (bitmapMatrix.a == 1 && bitmapMatrix.b == 0 && bitmapMatrix.c == 0 && bitmapMatrix.d == 1);
		#else
		final translated = false;
		#end
		#if (flight >= "0.6.0" && (hl || cpp || (js && flight_esm)))
		// Keep general nearest-neighbor draws on the original raster. Rebasing a
		// floating-point inverse can move an exact sample at a texel boundary.
		final smoothAffine = smoothing && colorTransform == null && bitmapMatrix != null
			&& Math.abs(bitmapMatrix.a * bitmapMatrix.d - bitmapMatrix.b * bitmapMatrix.c) >= 1e-6;
		if (!ownsSourceBitmap && (blendMode == null || blendMode == OpenFLBlendMode.NORMAL)
			&& ((translated && (colorTransform == null || colorTransform.alphaOffset == 0)) || smoothAffine))
		{
			// Keep untouched destination bytes out of the alpha round trip.
			// Expand in source space so rotation and scale include the bilinear taps.
			var bounds = new Rectangle(-1, -1, sourceBitmapData.width + 2, sourceBitmapData.height + 2);
			if (bitmapMatrix != null) bounds = DisplayObject.__transformRectangle(bounds, bitmapMatrix);
			if (Math.isFinite(bounds.x) && Math.isFinite(bounds.y) && Math.isFinite(bounds.right) && Math.isFinite(bounds.bottom))
			{
				final left = Math.max(clipped.left, Math.ffloor(bounds.left));
				final top = Math.max(clipped.top, Math.ffloor(bounds.top));
				final right = Math.min(clipped.right, Math.fceil(bounds.right));
				final bottom = Math.min(clipped.bottom, Math.fceil(bounds.bottom));
				if (left >= right || top >= bottom) return;
				clipped = new Rectangle(left, top, right - left, bottom - top);
				raster = clipped;
			}
		}
		#end
		var inverse = bitmapMatrix == null ? new Matrix() : bitmapMatrix.clone();
		inverse.invert();
		inverse.tx += inverse.a * raster.x + inverse.c * raster.y;
		inverse.ty += inverse.b * raster.x + inverse.d * raster.y;
		// BitmapData.draw maps pixel rectangles; Flight's affine samplers take destination pixel centres
		// (Flight 1fef0c29b), as Flash does, so the inverse matrix needs no index correction.
		final rasterWidth = Std.int(raster.width);
		final rasterHeight = Std.int(raster.height);
		#if (flight >= "0.6.0" && openfl_flight_native_host && (hl || cpp))
		final alphaOnlySample = !ownsSourceBitmap && translated && !smoothing && colorTransform != null
			&& colorTransform.redMultiplier == 1 && colorTransform.greenMultiplier == 1 && colorTransform.blueMultiplier == 1
			&& colorTransform.redOffset == 0 && colorTransform.greenOffset == 0 && colorTransform.blueOffset == 0 && colorTransform.alphaOffset == 0
			&& Math.isFinite(inverse.tx) && Math.isFinite(inverse.ty) && Math.isFinite(colorTransform.alphaMultiplier);
		final packedSource = alphaOnlySample ? FlightBitmap.createBitmapRegion(sourceBitmapData.__bitmap) : null;
		if (alphaOnlySample && raster == clipped && (blendMode == null || blendMode == OpenFLBlendMode.NORMAL)
			&& FlightBitmap.tryDrawAlphaScaledBitmap(FlightBitmap.createBitmapRegion(__bitmap, clipped.x, clipped.y, clipped.width, clipped.height),
				packedSource, inverse.tx, inverse.ty, colorTransform.alphaMultiplier, !transparent))
			return;
		#end
		#if (flight >= "0.6.0" && openfl_flight_native_host && (hl || cpp))
		// Nearest, untinted, normal: sample, composite and write back in one native pass, with the same pixels as the
		// straight transform and composite below.
		if (!ownsSourceBitmap && !smoothing && colorTransform == null && (blendMode == null || blendMode == OpenFLBlendMode.NORMAL)
			&& FlightBitmap.tryDrawAffineBitmap(FlightBitmap.createBitmapRegion(__bitmap, clipped.x, clipped.y, clipped.width, clipped.height),
				FlightBitmap.createBitmapRegion(sourceBitmapData.__bitmap), [inverse.a, inverse.b, inverse.c, inverse.d, inverse.tx, inverse.ty],
				Std.int(clipped.x - raster.x), Std.int(clipped.y - raster.y), !transparent))
			return;
		#end
		var transformed = BitmapStorage.create(rasterWidth, rasterHeight, 0);
		#if (flight >= "0.6.0" && openfl_flight_native_host && (hl || cpp))
		final sampled = alphaOnlySample && FlightBitmap.trySampleAlphaScaledBitmap(FlightBitmap.createBitmapRegion(transformed), packedSource,
			inverse.tx, inverse.ty, colorTransform.alphaMultiplier);
		#else
		final sampled = false;
		#end
		if (!sampled)
		{
			var sourceBitmap = __toStraightBitmap(sourceBitmapData);
			if (ownsSourceBitmap) sourceBitmapData.dispose();
			FlightBitmap.transformBitmap(FlightBitmap.createBitmapRegion(transformed), FlightBitmap.createBitmapRegion(sourceBitmap),
				[inverse.a, inverse.b, inverse.c, inverse.d, inverse.tx, inverse.ty], "transparent", smoothing ? "bilinear" : "nearest");
			BitmapStorage.dispose(sourceBitmap);
			if (colorTransform != null)
			{
				var transformedBitmapData = new BitmapData(rasterWidth, rasterHeight, true, 0);
				transformedBitmapData.__writeStraightRegion(transformed, transformedBitmapData.rect);
				transformedBitmapData.colorTransform(transformedBitmapData.rect, colorTransform);
				BitmapStorage.dispose(transformed);
				transformed = __toStraightBitmap(transformedBitmapData);
				transformedBitmapData.dispose();
			}
		}

		var destinationBitmap = __toStraightBitmap(this, Std.int(clipped.x), Std.int(clipped.y), Std.int(clipped.width), Std.int(clipped.height));
		var destination = FlightBitmap.createBitmapRegion(destinationBitmap);
		var transformedRegion = FlightBitmap.createBitmapRegion(transformed, clipped.x - raster.x, clipped.y - raster.y, clipped.width, clipped.height);
		FlightBitmap.compositeBitmapRegion(destination, transformedRegion, __flightBlendMode(blendMode));
		__writeStraightRegion(destinationBitmap, clipped, new Point());
		BitmapStorage.dispose(transformed);
		BitmapStorage.dispose(destinationBitmap);
	}

	#if (flight >= "0.6.0" && (hl || cpp))
	private function __drawTranslatedBitmap(source:BitmapData, matrix:Matrix, blendMode:BlendMode, clip:Rectangle):Bool
	{
		final x = matrix == null ? 0.0 : matrix.tx;
		final y = matrix == null ? 0.0 : matrix.ty;
		if (matrix != null && (matrix.a != 1 || matrix.d != 1 || matrix.b != 0 || matrix.c != 0
			|| !Math.isFinite(x) || !Math.isFinite(y) || x != Math.floor(x) || y != Math.floor(y)))
			return false;

		// An integer translation samples the original pixels directly, even when smoothing is enabled.
		final region = clip.intersection(new Rectangle(x, y, source.width, source.height));
		if (region.isEmpty()) return true;

		final columns = Std.int(region.width);
		final rows = Std.int(region.height);
		final input = __toStraightBitmap(source, Std.int(region.x - x), Std.int(region.y - y), columns, rows);
		var output:FlightBitmapHandle = null;
		try
		{
			output = __toStraightBitmap(this, Std.int(region.x), Std.int(region.y), columns, rows);
			FlightBitmap.compositeBitmapRegion(FlightBitmap.createBitmapRegion(output), FlightBitmap.createBitmapRegion(input), __flightBlendMode(blendMode));
			__writeStraightRegion(output, region, new Point());
		}
		catch (error:Dynamic)
		{
			BitmapStorage.dispose(input);
			if (output != null) BitmapStorage.dispose(output);
			throw error;
		}
		BitmapStorage.dispose(input);
		BitmapStorage.dispose(output);
		return true;
	}
	#end

	public function drawWithQuality(source:IBitmapDrawable, matrix:Matrix = null, colorTransform:ColorTransform = null, blendMode:BlendMode = null,
			clipRect:Rectangle = null, smoothing:Bool = false, quality:StageQuality = null):Void
	{
		draw(source, matrix, colorTransform, blendMode, clipRect, quality != StageQuality.LOW ? smoothing : false);
	}

	public function encode(rect:Rectangle, compressor:Object, byteArray:ByteArray = null):ByteArray
	{
		if (!readable || __bitmap == null || rect == null) return null;
		var format:String;
		var quality = 0.9;
		if (Std.isOfType(compressor, PNGEncoderOptions))
		{
			format = "png";
		}
		else if (Std.isOfType(compressor, JPEGEncoderOptions))
		{
			format = "jpeg";
			quality = (cast compressor : JPEGEncoderOptions).quality / 100;
		}
		else
		{
			return null;
		}

		var source = __toStraightBitmap(this);
		if (!rect.equals(this.rect))
		{
			var regionWidth = Std.int(Math.max(0, Math.ceil(rect.width)));
			var regionHeight = Std.int(Math.max(0, Math.ceil(rect.height)));
			var cropped = BitmapStorage.create(regionWidth, regionHeight, 0);
			FlightBitmap.copyBitmapPixels(FlightBitmap.createBitmapRegion(cropped),
				FlightBitmap.createBitmapRegion(source, Math.round(rect.x), Math.round(rect.y), regionWidth, regionHeight), false);
			BitmapStorage.dispose(source);
			source = cropped;
		}

		#if (js && flight_esm && flight >= "0.6.0")
		var encoded = WebImageCodecs.encodeBitmap(source, format, quality);
		#elseif (flight >= "0.6.0" && (hl || cpp))
		var encoded = FlightBitmap.encodeBitmap(source, format, quality);
		BitmapStorage.dispose(source);
		#else
		var encoded:FlightUInt8Array = FlightBitmap.encodeBitmap(cast Application.__flightHost, source, format, quality);
		#end
		if (encoded == null) return null;
		if (byteArray == null) byteArray = new ByteArray();
		for (index in 0...encoded.length)
			byteArray.writeByte(#if (flight >= "0.6.0" && ((js && flight_esm) || hl || cpp)) encoded.get(index) #else encoded[index] #end);
		return byteArray;
	}

	public function fillRect(rect:Rectangle, color:Int):Void
	{
		if (!readable || __bitmap == null || rect == null) return;
		var clipped = __clipRectangle(rect);
		if (clipped == null) return;
		if (!transparent) color = 0xFF000000 | (color & 0xFFFFFF);
		final premultiplied = BitmapStorage.isPremultiplied(__bitmap);
		#if openfl_flight_native_host
		final straight = __argbToFlight(color, false);
		final rgba = premultiplied ? __premultiplyNativePixel(straight) : straight;
		#else
		final rgba = __argbToFlight(color, premultiplied);
		#end
		#if openfl_flight_native_host
		final coversBitmap = clipped.width == width && clipped.height == height;
		// A repeated clear leaves the same pixels in the renderer's existing texture.
		if (coversBitmap && __fullFillVersion != null && __fullFillColor == rgba
			&& FlightBitmap.getVersion(__bitmap) == __fullFillVersion) return;
		#end
		BitmapStorage.fill(__bitmap, clipped, rgba);
		#if openfl_flight_native_host
		if (coversBitmap)
		{
			__fullFillColor = rgba;
			__fullFillVersion = FlightBitmap.getVersion(__bitmap);
		}
		#end
	}

	public function floodFill(x:Int, y:Int, color:Int):Void
	{
		if (!readable || __bitmap == null || x < 0 || y < 0 || x >= width || y >= height) return;
		if (!transparent) color = 0xFF000000 | (color & 0xFFFFFF);
		BitmapStorage.floodFill(__bitmap, x, y, __argbToFlight(color, BitmapStorage.isPremultiplied(__bitmap)));
	}

	public static function fromBase64(base64:String, type:String):BitmapData
	{
		#if (flight >= "0.6.0" && (hl || cpp))
		return __fromNativeImage(NativeImageCodecs.decodeBase64(base64)) ?? new BitmapData(0, 0, true, 0);
		#elseif (lime && !(js && html5))
		return fromImage(Image.fromBase64(base64, type)) ?? new BitmapData(0, 0, true, 0);
		#else
		return null;
		#end
	}

	public static function fromBytes(bytes:ByteArray, rawAlpha:ByteArray = null):BitmapData
	{
		#if (flight >= "0.6.0" && (hl || cpp))
		return __fromNativeImage(NativeImageCodecs.decode(bytes), rawAlpha) ?? new BitmapData(0, 0, true, 0);
		#elseif (lime && !(js && html5))
		final image = Image.fromBytes(bytes);
		if (image != null && image.buffer != null && rawAlpha != null)
		{
			final data = image.buffer.data;
			for (index in 0...Std.int(Math.min(image.width * image.height, rawAlpha.bytesAvailable)))
				data[index * 4 + 3] = rawAlpha.readUnsignedByte();
		}
		return fromImage(image) ?? new BitmapData(0, 0, true, 0);
		#else
		return null;
		#end
	}

	#if (js && html5)
	public static function fromCanvas(canvas:CanvasElement, transparent:Bool = true):BitmapData
	{
		if (canvas == null) return null;
		#if (flight >= "0.6.0" && flight_esm)
		if (canvas.width == 0 || canvas.height == 0) return null;
		var bitmap = FlightBitmap.createBitmapFromImageSource(HostWeb.webHostBitmapReadback, canvas, canvas.width, canvas.height);
		if (bitmap == null) return null;
		#else
		var bitmap = FlightBitmap.createBitmapFromCanvas(cast canvas);
		#end
		var result = new BitmapData(Std.int(bitmap.width), Std.int(bitmap.height), transparent, 0);
		result.__writeStraightRegion(bitmap, result.rect);
		return result;
	}
	#end

	public static function fromFile(path:String):BitmapData
	{
		#if (flight >= "0.6.0" && (hl || cpp))
		return __fromNativeImage(NativeImageCodecs.decodeFile(path));
		#elseif (lime && !(js && html5))
		return fromImage(Image.fromFile(path));
		#else
		return null;
		#end
	}

	#if (flight >= "0.6.0" && (hl || cpp))
	@:noCompletion private static function __fromNativeImage(image:DecodedImagePixels, ?rawAlpha:ByteArray):BitmapData
	{
		if (image == null) return null;
		final result = new BitmapData(0, 0, true, 0);
		result.__applyNativeImage(image, rawAlpha);
		return result;
	}

	@:noCompletion private function __loadNativeEmbeddedBitmap(bytes:haxe.io.Bytes):Void
	{
		final image = NativeImageCodecs.decode(bytes);
		if (image != null) __applyNativeImage(image);
	}

	private function __applyNativeImage(image:DecodedImagePixels, ?rawAlpha:ByteArray):Void
	{
		final pixels = haxe.io.Bytes.alloc(image.width * image.height * 4);
		for (index in 0...image.width * image.height)
		{
			final offset = index * 4;
			final alpha = rawAlpha != null && rawAlpha.bytesAvailable > 0 ? rawAlpha.readUnsignedByte() : image.pixels.get(offset + 3);
			pixels.set(offset, Math.round(image.pixels.get(offset) * alpha / 255));
			pixels.set(offset + 1, Math.round(image.pixels.get(offset + 1) * alpha / 255));
			pixels.set(offset + 2, Math.round(image.pixels.get(offset + 2) * alpha / 255));
			pixels.set(offset + 3, alpha);
		}
		final bitmap = BitmapStorage.createPremultiplied(image.width, image.height, 0);
		final bounds = new Rectangle(0, 0, image.width, image.height);
		BitmapStorage.writeRegion(bitmap, bounds, pixels);
		width = image.width;
		height = image.height;
		rect = bounds;
		__replaceBitmap(bitmap);
	}
	#end

	#if lime
	public static function fromImage(image:Image, transparent:Bool = true):BitmapData
	{
		if (image == null || image.buffer == null || image.width <= 0 || image.height <= 0) return null;
		#if (sys && openfl_flight_native_host)
		// Stock makes the image its storage, converting it to premultiplied BGRA32; its bytes then become the
		// bitmap's as they are
		image.format = lime.graphics.PixelFormat.BGRA32;
		image.premultiplied = true;
		if (transparent && __isRawImage(image))
		{
			final raw = new BitmapData(image.width, image.height, true, 0);
			raw.__writeRawImage(image);
			raw.__adoptImage(image);
			return raw;
		}
		#end
		var source = image.getPixels(new lime.math.Rectangle(0, 0, image.width, image.height), lime.graphics.PixelFormat.RGBA32);
		if (source == null) return null;

		var result = new BitmapData(image.width, image.height, transparent, 0);
		#if (flight >= "0.6.0" && (hl || cpp))
		for (y in 0...image.height)
			for (x in 0...image.width)
			{
				final i = (y * image.width + x) * 4;
				final alpha = transparent ? source.get(i + 3) : 0xFF;
				result.setPixel32(x, y, (alpha << 24) | (source.get(i) << 16) | (source.get(i + 1) << 8) | source.get(i + 2));
			}
		#else
		var straightPixels = new FlightUInt8ClampedArray(image.width * image.height * 4);
		for (i in 0...straightPixels.length)
		{
			straightPixels[i] = (!transparent && (i & 3) == 3) ? 0xFF : source.get(i);
		}
		var pixels = new FlightUInt8ClampedArray(straightPixels.length);
		FlightBitmap.premultiplyBitmapPixels(pixels, straightPixels, straightPixels.length);
		FlightBitmap.writeBitmapPixels(FlightBitmap.createBitmapRegion(result.__bitmap), pixels);
		#end
		result.__adoptImage(image);
		return result;
	}
	#elseif (openfljs && js)
	// The Lime-free npm package declares fromImage(image: any) like the published openfl package.
	// It reads a Lime Image by shape: width, height, offsetX/offsetY and an ImageBuffer with data,
	// width, format (RGBA32 0, ARGB32 1, BGRA32 2) and premultiplied.
	public static function fromImage(image:Dynamic, transparent:Bool = true):BitmapData
	{
		if (image == null || image.buffer == null) return null;
		final width:Int = image.width;
		final height:Int = image.height;
		final buffer:Dynamic = image.buffer;
		final data:Dynamic = buffer.data;
		if (width <= 0 || height <= 0 || data == null) return null;
		final stride:Int = buffer.width != null ? buffer.width : width;
		final offsetX:Int = image.offsetX != null ? image.offsetX : 0;
		final offsetY:Int = image.offsetY != null ? image.offsetY : 0;
		final format:Int = buffer.format != null ? buffer.format : 0;
		final premultiplied = buffer.premultiplied == true;
		final straightPixels = new FlightUInt8ClampedArray(width * height * 4);
		for (y in 0...height)
			for (x in 0...width)
			{
				final source = ((y + offsetY) * stride + x + offsetX) * 4;
				var r:Int, g:Int, b:Int, a:Int;
				switch (format)
				{
					case 1:
						a = data[source]; r = data[source + 1]; g = data[source + 2]; b = data[source + 3];
					case 2:
						b = data[source]; g = data[source + 1]; r = data[source + 2]; a = data[source + 3];
					default:
						r = data[source]; g = data[source + 1]; b = data[source + 2]; a = data[source + 3];
				}
				if (premultiplied && a > 0 && a < 0xFF)
				{
					r = Std.int(Math.min(0xFF, Math.round(r * 0xFF / a)));
					g = Std.int(Math.min(0xFF, Math.round(g * 0xFF / a)));
					b = Std.int(Math.min(0xFF, Math.round(b * 0xFF / a)));
				}
				final target = (y * width + x) * 4;
				straightPixels[target] = r;
				straightPixels[target + 1] = g;
				straightPixels[target + 2] = b;
				straightPixels[target + 3] = transparent ? a : 0xFF;
			}
		final result = new BitmapData(width, height, transparent, 0);
		final pixels = new FlightUInt8ClampedArray(straightPixels.length);
		FlightBitmap.premultiplyBitmapPixels(pixels, straightPixels, straightPixels.length);
		FlightBitmap.writeBitmapPixels(FlightBitmap.createBitmapRegion(result.__bitmap), pixels);
		result.image = image;
		return result;
	}
	#end

	public static function fromTexture(texture:TextureBase):BitmapData
	{
		if (texture == null) return null;
		var result = new BitmapData(texture.__width, texture.__height, true, 0);
		result.readable = false;
		result.__replaceBitmap(null);
		result.__texture = texture;
		result.image = null;
		return result;
	}

	public function generateFilterRect(sourceRect:Rectangle, filter:BitmapFilter):Rectangle
	{
		return sourceRect == null ? null : sourceRect.clone();
	}

	public function getColorBoundsRect(mask:Int, color:Int, findColor:Bool = true):Rectangle
	{
		if (!readable || __bitmap == null) return new Rectangle(0, 0, width, height);
		if (!transparent)
		{
			mask |= 0xFF000000;
			color |= 0xFF000000;
		}
		// Lime compares the masked pixel with the complete requested color. Flight
		// masks both operands, so handle impossible matches before delegating.
		if ((color & ~mask) != 0) return findColor ? new Rectangle() : new Rectangle(0, 0, width, height);
		var bitmap = __toStraightBitmap(this);
		var bounds = FlightBitmap.getBitmapColorBoundsRectangle(FlightBitmap.createBitmapRegion(bitmap), __argbToFlight(mask, false),
			__argbToFlight(color, false), findColor);
		BitmapStorage.dispose(bitmap);
		return bounds == null ? new Rectangle() : new Rectangle(bounds.x, bounds.y, bounds.width, bounds.height);
	}

	@:dox(hide) public function getIndexBuffer(context:Context3D, scale9Grid:Rectangle = null):IndexBuffer3D
	{
		if (!__isValid || context == null || (@:privateAccess context.gl) == null) return null;
		if (__indexBuffer != null && __indexBufferContext == context && __sameGrid(__indexBufferGrid, scale9Grid)) return __indexBuffer;

		final indices = BitmapBufferGeometry.indices(scale9Grid);
		final buffer = context.createIndexBuffer(indices.length);
		try
		{
			buffer.uploadFromVector(Vector.ofArray(indices), 0, indices.length);
		}
		catch (error:Dynamic)
		{
			buffer.dispose();
			throw error;
		}
		if (__indexBuffer != null) __indexBuffer.dispose();
		__indexBuffer = buffer;
		__indexBufferContext = context;
		__indexBufferGrid = scale9Grid == null ? null : scale9Grid.clone();
		return buffer;
	}

	@SuppressWarnings("checkstyle:Dynamic")
	@:dox(hide) public function getSurface():#if lime CairoImageSurface #else Dynamic #end
	{
		#if (lime && lime_cairo && flight >= "0.6.0" && (hl || cpp))
		if (!readable || __bitmap == null || width == 0 || height == 0) return null;
		if (__cairoView == null) __cairoView = new openfl.display._internal.BitmapCairoView(this);
		else __cairoView.exchange();
		return __cairoView.surface;
		#elseif (lime_cairo && lime_cffi && !js)
		if (!readable || __bitmap == null || width == 0 || height == 0) return null;
		return BitmapStorage.toCairoSurface(__bitmap, width, height);
		#else
		return null;
		#end
	}

	@:dox(hide) public function getTexture(context:Context3D):TextureBase
	{
		if (!__isValid || context == null) return null;
		final current = __texture != null && __texture.__context == context;
		if (!readable || __bitmap == null) return current ? __texture : null;
		#if (lime && lime_cairo && flight >= "0.6.0" && (hl || cpp))
		if (__cairoView != null) __cairoView.exchange();
		#end

		if (!current || __texture.__width != width || __texture.__height != height)
		{
			__texture = context.createRectangleTexture(width, height, Context3DTextureFormat.BGRA, false);
			__textureVersion = null;
		}
		final version:Null<Float> = #if openfl_flight_native_host FlightBitmap.getVersion(__bitmap) #elseif js __bitmap.version #else null #end;
		if (version == null || version != __textureVersion)
		{
			#if (openfl_power_of_two && ((js && html5) || openfl_flight_native_host))
			if (__texture.__glTexture != null)
			{
				// Keep the logical RectangleTexture size. The bitmap quad uses
				// coordinates normalized to the zero-padded backing allocation.
				__texture.__uploadGLBitmap(this, @:privateAccess BitmapBufferGeometry.powerOfTwo(width),
					@:privateAccess BitmapBufferGeometry.powerOfTwo(height), 0);
			}
			else
			#end
			(cast __texture : RectangleTexture).uploadFromBitmapData(this);
			__textureVersion = version;
		}
		return __texture;
	}

	@:dox(hide) public function getVertexBuffer(context:Context3D, scale9Grid:Rectangle = null, targetObject:DisplayObject = null):VertexBuffer3D
	{
		if (!__isValid || context == null || (@:privateAccess context.gl) == null) return null;
		final grid = targetObject == null ? null : scale9Grid;
		final displayWidth = grid == null ? width : targetObject.width;
		final displayHeight = grid == null ? height : targetObject.height;
		final scaleX = grid == null ? 1.0 : targetObject.scaleX;
		final scaleY = grid == null ? 1.0 : targetObject.scaleY;
		if (__vertexBuffer != null && __vertexBufferContext == context && __sameGrid(__vertexBufferGrid, grid)
			&& __vertexBufferWidth == displayWidth && __vertexBufferHeight == displayHeight && __vertexBufferScaleX == scaleX
			&& __vertexBufferScaleY == scaleY) return __vertexBuffer;

		final vertices = BitmapBufferGeometry.vertices(width, height, grid, displayWidth, displayHeight, scaleX, scaleY);
		final count = Std.int(vertices.length / BitmapBufferGeometry.STRIDE);
		final buffer = context.createVertexBuffer(count, BitmapBufferGeometry.STRIDE);
		try
		{
			buffer.uploadFromVector(Vector.ofArray(vertices), 0, count);
		}
		catch (error:Dynamic)
		{
			buffer.dispose();
			throw error;
		}
		if (__vertexBuffer != null) __vertexBuffer.dispose();
		__vertexBuffer = buffer;
		__vertexBufferContext = context;
		__vertexBufferGrid = grid == null ? null : grid.clone();
		__vertexBufferWidth = displayWidth;
		__vertexBufferHeight = displayHeight;
		__vertexBufferScaleX = scaleX;
		__vertexBufferScaleY = scaleY;
		return buffer;
	}

	private static inline function __sameGrid(previous:Rectangle, current:Rectangle):Bool
	{
		return previous == null ? current == null : previous.equals(current);
	}

	public function getPixel(x:Int, y:Int):Int
	{
		var color = getPixel32(x, y);
		return color >>> 24 == 0 && __bitmap != null && BitmapStorage.isPremultiplied(__bitmap) ? 0 : color & 0xFFFFFF;
	}

	public function getPixel32(x:Int, y:Int):Int
	{
		if (!readable || __bitmap == null || x < 0 || y < 0 || x >= width || y >= height) return 0;
		return __flightToArgb(BitmapStorage.read(__bitmap, x, y), BitmapStorage.isPremultiplied(__bitmap));
	}

	public function getPixels(rect:Rectangle):ByteArray
	{
		if (!readable || __bitmap == null) return null;
		if (rect == null) rect = this.rect;
		var left = Std.int(rect.x);
		var top = Std.int(rect.y);
		var right = left + Std.int(Math.max(0, rect.width));
		var bottom = top + Std.int(Math.max(0, rect.height));
		var result = new ByteArray();
		result.endian = Endian.BIG_ENDIAN;
		#if (openfl_flight_native_host && flight >= "0.6.0" && (hl || cpp))
		if (__wholeRegion(rect, left, top, right - left, bottom - top))
		{
			// One Flight read and one conversion pass give the same bytes as the getPixel32 loop.
			final premultiplied = BitmapStorage.isPremultiplied(__bitmap);
			final pixels = BitmapStorage.readRegion(__bitmap, left, top, right - left, bottom - top);
			final out = haxe.io.Bytes.alloc(pixels.length);
			var at = 0;
			while (at < pixels.length)
			{
				final argb = __flightToArgb((pixels.get(at) << 24) | (pixels.get(at + 1) << 16) | (pixels.get(at + 2) << 8) | pixels.get(at + 3),
					premultiplied);
				out.set(at, argb >>> 24);
				out.set(at + 1, (argb >>> 16) & 0xFF);
				out.set(at + 2, (argb >>> 8) & 0xFF);
				out.set(at + 3, argb & 0xFF);
				at += 4;
			}
			result.writeBytes(ByteArray.fromBytes(out), 0, out.length);
			result.position = 0;
			return result;
		}
		#end
		for (y in top...bottom)
			for (x in left...right)
				result.writeUnsignedInt(getPixel32(x, y));
		result.position = 0;
		return result;
	}

	public function getVector(rect:Rectangle):Vector<UInt>
	{
		var result = new Vector<UInt>();
		if (rect == null) return result;
		var left = Std.int(Math.max(0, rect.x));
		var top = Std.int(Math.max(0, rect.y));
		var right = Std.int(Math.min(width, rect.x + rect.width));
		var bottom = Std.int(Math.min(height, rect.y + rect.height));
		for (y in top...bottom)
			for (x in left...right)
				result.push(getPixel32(x, y));
		return result;
	}

	public function histogram(hRect:Rectangle = null):Array<Array<Int>>
	{
		if (!readable || __bitmap == null) return [for (_ in 0...4) [for (_ in 0...256) 0]];
		var source = hRect == null ? rect : hRect;
		var bitmap = __toStraightBitmap(this);
		var histogram = FlightBitmap.getBitmapHistogram(FlightBitmap.createBitmapRegion(bitmap, source.x, source.y, source.width, source.height));
		BitmapStorage.dispose(bitmap);
		return [
			[for (value in histogram.red) Std.int(value)],
			[for (value in histogram.green) Std.int(value)],
			[for (value in histogram.blue) Std.int(value)],
			[for (value in histogram.alpha) Std.int(value)]
		];
	}

	public function hitTest(firstPoint:Point, firstAlphaThreshold:Int, secondObject:Object, secondBitmapDataPoint:Point = null,
			secondAlphaThreshold:Int = 1):Bool
	{
		if (!readable || __bitmap == null || firstPoint == null || secondObject == null) return false;
		if (Std.isOfType(secondObject, Bitmap)) secondObject = (cast secondObject : Bitmap).bitmapData;
		// As Flash and OpenFL 9.6.0: a pixel is opaque when its alpha reaches the threshold, and a threshold
		// below 1 is 1, so a fully transparent pixel never hits
		if (firstAlphaThreshold < 1) firstAlphaThreshold = 1;
		if (secondAlphaThreshold < 1) secondAlphaThreshold = 1;

		if (Std.isOfType(secondObject, Point))
		{
			var point:Point = cast secondObject;
			var x = Std.int(point.x - firstPoint.x);
			var y = Std.int(point.y - firstPoint.y);
			return x >= 0 && y >= 0 && x < width && y < height && __alphaAt(x, y) >= firstAlphaThreshold;
		}

		if (Std.isOfType(secondObject, Rectangle))
		{
			var second:Rectangle = cast secondObject;
			var left = Std.int(Math.max(0, second.x - firstPoint.x));
			var top = Std.int(Math.max(0, second.y - firstPoint.y));
			var right = Std.int(Math.min(width, second.x - firstPoint.x + second.width));
			var bottom = Std.int(Math.min(height, second.y - firstPoint.y + second.height));
			for (y in top...bottom)
				for (x in left...right)
					if (__alphaAt(x, y) >= firstAlphaThreshold) return true;
			return false;
		}

		if (Std.isOfType(secondObject, BitmapData))
		{
			var second:BitmapData = cast secondObject;
			if (!second.readable || second.__bitmap == null) return false;
			var offsetX = secondBitmapDataPoint == null ? 0 : Math.round(secondBitmapDataPoint.x - firstPoint.x);
			var offsetY = secondBitmapDataPoint == null ? 0 : Math.round(secondBitmapDataPoint.y - firstPoint.y);
			var left = Std.int(Math.max(0, offsetX));
			var top = Std.int(Math.max(0, offsetY));
			var right = Std.int(Math.min(width, offsetX + second.width));
			var bottom = Std.int(Math.min(height, offsetY + second.height));
			for (y in top...bottom)
				for (x in left...right)
				{
					if (__alphaAt(x, y) >= firstAlphaThreshold
						&& second.__alphaAt(x - offsetX, y - offsetY) >= secondAlphaThreshold) return true;
				}
		}
		return false;
	}

	public static function loadFromBase64(base64:String, type:String):Future<BitmapData>
	{
		#if (js && flight_esm && flight >= "0.6.0")
		if (base64 == null) return cast Future.withError("No encoded bitmap data");
		try
		{
			return __loadWebBitmap(ByteArray.fromBytes(haxe.crypto.Base64.decode(base64)), null, type);
		}
		catch (error:Dynamic)
		{
			return cast Future.withError(error);
		}
		#else
		return cast Future.withError("Flight bitmap decoding is not implemented");
		#end
	}

	public static function loadFromBytes(bytes:ByteArray, rawAlpha:ByteArray = null):Future<BitmapData>
	{
		#if (js && flight_esm && flight >= "0.6.0")
		return __loadWebBitmap(bytes, rawAlpha);
		#else
		return cast Future.withError("Flight bitmap decoding is not implemented");
		#end
	}

	public static function loadFromFile(path:String):Future<BitmapData>
	{
		#if (js && flight_esm && flight >= "0.6.0")
		return ByteArray.loadFromFile(path).then(bytes -> loadFromBytes(bytes));
		#else
		return cast Future.withError("Flight bitmap decoding is not implemented");
		#end
	}

	#if (js && flight_esm && flight >= "0.6.0")
	@:noCompletion private function __applyEmbeddedBitmap(source:BitmapData):Void
	{
		width = source.width;
		height = source.height;
		rect = new Rectangle(0, 0, width, height);
		readable = true;
		__isValid = true;
		__replaceBitmap(source.__bitmap);
	}

	@:noCompletion private static function __loadWebBitmap(bytes:ByteArray, rawAlpha:ByteArray, ?mimeType:String):Future<BitmapData>
	{
		if (bytes == null || bytes.length == 0) return cast Future.withError("No encoded bitmap data");
		var alpha:haxe.io.Bytes = rawAlpha;
		if (alpha != null) alpha = alpha.sub(0, alpha.length);
		var promise = new Promise<BitmapData>();
		WebImageCodecs.decode(bytes, mimeType).then(decoded -> {
			if (decoded == null) throw new Error("Unable to decode the bitmap image");
			final width = decoded.width;
			final height = decoded.height;
			final pixels = new FlightUInt8Array(decoded.pixels.getData(), 0, decoded.pixels.length);
			if (alpha != null)
			{
				if (alpha.length < width * height) throw new Error("Bitmap alpha data is shorter than the image");
				for (index in 0...width * height)
					pixels[index * 4 + 3] = alpha.get(index);
			}
			var result = new BitmapData(width, height, true, 0);
			var premultiplied = new FlightUInt8Array(pixels.length);
			FlightBitmap.premultiplyBitmapPixels(premultiplied, pixels, pixels.length);
			FlightBitmap.writeBitmapPixels(FlightBitmap.createBitmapRegion(result.__bitmap), premultiplied);
			promise.complete(result);
			return null;
		}).catchError(error -> {
			promise.error(error);
			return null;
		});
		return promise.future;
	}
	#end

	public function lock():Void {}

	public function merge(sourceBitmapData:BitmapData, sourceRect:Rectangle, destPoint:Point, redMultiplier:UInt, greenMultiplier:UInt, blueMultiplier:UInt,
			alphaMultiplier:UInt):Void
	{
		if (!readable || __bitmap == null || sourceBitmapData == null || !sourceBitmapData.readable || sourceBitmapData.__bitmap == null
			|| sourceRect == null || destPoint == null) return;
		var regionWidth = Std.int(Math.max(0, sourceRect.width));
		var regionHeight = Std.int(Math.max(0, sourceRect.height));
		if (regionWidth == 0 || regionHeight == 0) return;
		var sourceBitmap = __toStraightBitmap(sourceBitmapData);
		var destinationBitmap = __toStraightBitmap(this);
		var originalDestination = BitmapStorage.clone(destinationBitmap);
		var source = FlightBitmap.createBitmapRegion(sourceBitmap, sourceRect.x, sourceRect.y, regionWidth, regionHeight);
		var destination = FlightBitmap.createBitmapRegion(destinationBitmap, destPoint.x, destPoint.y, regionWidth, regionHeight);
		FlightBitmap.mergeBitmap(destination, source, redMultiplier / 256, greenMultiplier / 256, blueMultiplier / 256, alphaMultiplier / 256);

		// Flight rounds blended channels; OpenFL truncates the 8.8 fixed-point
		// result. Correct that adapter-level difference before storing the pixels.
		for (offsetY in 0...regionHeight)
			for (offsetX in 0...regionWidth)
			{
				var sourceX = Std.int(sourceRect.x) + offsetX;
				var sourceY = Std.int(sourceRect.y) + offsetY;
				var destinationX = Std.int(destPoint.x) + offsetX;
				var destinationY = Std.int(destPoint.y) + offsetY;
				if (sourceX < 0 || sourceY < 0 || sourceX >= sourceBitmapData.width || sourceY >= sourceBitmapData.height || destinationX < 0
					|| destinationY < 0 || destinationX >= width || destinationY >= height) continue;
				var sourceColor = Std.int(BitmapStorage.read(sourceBitmap, sourceX, sourceY));
				var destinationColor = Std.int(BitmapStorage.read(originalDestination, destinationX, destinationY));
				var mergedColor = (__mergeComponent((sourceColor >>> 24) & 0xFF, (destinationColor >>> 24) & 0xFF,
					redMultiplier) << 24) | (__mergeComponent((sourceColor >>> 16) & 0xFF, (destinationColor >>> 16) & 0xFF,
						greenMultiplier) << 16) | (__mergeComponent((sourceColor >>> 8) & 0xFF, (destinationColor >>> 8) & 0xFF,
							blueMultiplier) << 8) | __mergeComponent(sourceColor & 0xFF, destinationColor & 0xFF, alphaMultiplier);
				BitmapStorage.write(destinationBitmap, destinationX, destinationY, mergedColor);
			}
		__writeStraightRegion(destinationBitmap, new Rectangle(destPoint.x, destPoint.y, regionWidth, regionHeight));
		BitmapStorage.dispose(originalDestination);
		BitmapStorage.dispose(sourceBitmap);
		BitmapStorage.dispose(destinationBitmap);
	}

	public function noise(randomSeed:Int, low:Int = 0, high:Int = 255, channelOptions:Int = 7, grayScale:Bool = false):Void
	{
		if (!readable || __bitmap == null || width == 0 || height == 0) return;
		var rand = function():Int
		{
			#if js
			randomSeed = js.Syntax.code("(Math.imul({0}, 1103515245) + 12345) | 0", randomSeed);
			#else
			randomSeed = randomSeed * 1103515245 + 12345;
			#end
			return Std.int(Math.abs(randomSeed / 65536)) % 32768;
		};
		rand();
		var range = high - low;
		for (y in 0...height) for (x in 0...width)
		{
			var red = 0;
			var green = 0;
			var blue = 0;
			var alpha = 255;
			if (grayScale)
			{
				red = low + (rand() % range);
				green = red;
				blue = red;
			}
			else
			{
				if ((channelOptions & 1) != 0) red = low + (rand() % range);
				if ((channelOptions & 2) != 0) green = low + (rand() % range);
				if ((channelOptions & 4) != 0) blue = low + (rand() % range);
				if ((channelOptions & 8) != 0) alpha = low + (rand() % range);
			}
			setPixel32(x, y, (alpha << 24) | (red << 16) | (green << 8) | blue);
		}
	}

	public function paletteMap(sourceBitmapData:BitmapData, sourceRect:Rectangle, destPoint:Point, redArray:Array<Int> = null, greenArray:Array<Int> = null,
			blueArray:Array<Int> = null, alphaArray:Array<Int> = null):Void
	{
		if (!readable || __bitmap == null || sourceBitmapData == null || !sourceBitmapData.readable || sourceBitmapData.__bitmap == null
			|| sourceRect == null || destPoint == null) return;
		var regionWidth = Std.int(Math.max(0, sourceRect.width));
		var regionHeight = Std.int(Math.max(0, sourceRect.height));
		if (regionWidth == 0 || regionHeight == 0) return;
		var pixels = sourceBitmapData.getPixels(sourceRect);
		for (index in 0...(regionWidth * regionHeight))
		{
			var color = pixels.readUnsignedInt();
			var red = redArray == null ? color & 0x00FF0000 : redArray[(color >>> 16) & 0xFF];
			var green = greenArray == null ? color & 0x0000FF00 : greenArray[(color >>> 8) & 0xFF];
			var blue = blueArray == null ? color & 0x000000FF : blueArray[color & 0xFF];
			var alpha = alphaArray == null ? color & 0xFF000000 : alphaArray[(color >>> 24) & 0xFF];
			pixels.position = index * 4;
			pixels.writeUnsignedInt(red + green + blue + alpha);
		}
		pixels.position = 0;
		setPixels(new Rectangle(destPoint.x, destPoint.y, regionWidth, regionHeight), pixels);
	}

	public function perlinNoise(baseX:Float, baseY:Float, numOctaves:UInt, randomSeed:Int, stitch:Bool, fractalNoise:Bool, channelOptions:UInt = 7,
			grayScale:Bool = false, offsets:Array<Point> = null):Void
	{
		if (!readable || __bitmap == null || width == 0 || height == 0) return;
		var noise = new PerlinNoise(randomSeed, numOctaves, channelOptions, grayScale, 0.5, stitch, 0.15);
		noise.fill(this, baseX, baseY, 0);
	}

	public function scroll(x:Int, y:Int):Void
	{
		if (!readable || __bitmap == null || (x == 0 && y == 0)) return;
		var sourceBitmap = BitmapStorage.clone(__bitmap);
		var source = FlightBitmap.createBitmapRegion(sourceBitmap, 0, 0, width, height);
		var destination = FlightBitmap.createBitmapRegion(__bitmap, x, y, width, height);
		FlightBitmap.copyBitmapPixels(destination, source, false);
		BitmapStorage.dispose(sourceBitmap);
	}

	public function setPixel(x:Int, y:Int, color:Int):Void
	{
		if (!readable || __bitmap == null || x < 0 || y < 0 || x >= width || y >= height) return;
		var alpha = BitmapStorage.read(__bitmap, x, y) & 0xFF;
		BitmapStorage.write(__bitmap, x, y, __argbToFlight((alpha << 24) | (color & 0xFFFFFF), BitmapStorage.isPremultiplied(__bitmap)));
	}

	public function setPixel32(x:Int, y:Int, color:Int):Void
	{
		if (!readable || __bitmap == null || x < 0 || y < 0 || x >= width || y >= height) return;
		if (!transparent) color = 0xFF000000 | (color & 0xFFFFFF);
		BitmapStorage.write(__bitmap, x, y, __argbToFlight(color, BitmapStorage.isPremultiplied(__bitmap)));
	}

	public function setPixels(rect:Rectangle, byteArray:ByteArray):Void
	{
		if (!readable || __bitmap == null || rect == null) return;
		var regionWidth = Std.int(Math.max(0, rect.width));
		var regionHeight = Std.int(Math.max(0, rect.height));
		var length = regionWidth * regionHeight * 4;
		if (byteArray.bytesAvailable < length) throw new Error("End of file was encountered.", 2030);
		if (length == 0) return;

		var left = Std.int(rect.x);
		var top = Std.int(rect.y);
		var position = byteArray.position;
		#if (openfl_flight_native_host && flight >= "0.6.0" && (hl || cpp))
		if (__wholeRegion(rect, left, top, regionWidth, regionHeight))
		{
			// One conversion pass and one Flight write give the same pixels as the setPixel32 loop.
			final premultiplied = BitmapStorage.isPremultiplied(__bitmap);
			final big = byteArray.endian == Endian.BIG_ENDIAN;
			final pixels = haxe.io.Bytes.alloc(length);
			var at = 0;
			while (at < length)
			{
				final p = position + at;
				final argb = big ? (byteArray[p] << 24) | (byteArray[p + 1] << 16) | (byteArray[p + 2] << 8) | byteArray[p + 3]
					: (byteArray[p + 3] << 24) | (byteArray[p + 2] << 16) | (byteArray[p + 1] << 8) | byteArray[p];
				final stored = __argbToFlight(transparent ? argb : 0xFF000000 | (argb & 0xFFFFFF), premultiplied);
				pixels.set(at, stored >>> 24);
				pixels.set(at + 1, (stored >>> 16) & 0xFF);
				pixels.set(at + 2, (stored >>> 8) & 0xFF);
				pixels.set(at + 3, stored & 0xFF);
				at += 4;
			}
			BitmapStorage.writeRegion(__bitmap, new Rectangle(left, top, regionWidth, regionHeight), pixels);
			return;
		}
		#end
		for (y in top...top + regionHeight)
			for (x in left...left + regionWidth)
				setPixel32(x, y, byteArray.readUnsignedInt());
		byteArray.position = position;
	}

	public function setVector(rect:Rectangle, inputVector:Vector<UInt>):Void
	{
		if (rect == null || inputVector == null) return;
		var index = 0;
		var left = Std.int(Math.max(0, rect.x));
		var top = Std.int(Math.max(0, rect.y));
		var right = Std.int(Math.min(width, rect.x + rect.width));
		var bottom = Std.int(Math.min(height, rect.y + rect.height));
		for (y in top...bottom)
			for (x in left...right)
			{
				if (index >= inputVector.length) return;
				setPixel32(x, y, inputVector[index++]);
			}
	}

	public function threshold(sourceBitmapData:BitmapData, sourceRect:Rectangle, destPoint:Point, operation:String, threshold:Int, color:Int = 0x00000000,
			mask:Int = 0xFFFFFFFF, copySource:Bool = false):Int
	{
		if (!readable || __bitmap == null || sourceBitmapData == null || !sourceBitmapData.readable || sourceBitmapData.__bitmap == null
			|| sourceRect == null || destPoint == null) return 0;
		// Lime compares unsigned RGBA values and applies the mask to the source pixel.
		final rgbaMask = __argbToFlight(mask, false);
		final comparison = __argbToFlight(threshold, false) ^ 0x80000000;
		final matches:Int->Bool = switch (operation)
		{
			case "<": value -> value < comparison;
			case "<=": value -> value <= comparison;
			case ">": value -> value > comparison;
			case ">=": value -> value >= comparison;
			case "==": value -> value == comparison;
			case "!=": value -> value != comparison;
			default: return 0;
		};
		final sx = Math.max(0, sourceRect.x);
		final sy = Math.max(0, sourceRect.y);
		final dx = Math.max(0, destPoint.x);
		final dy = Math.max(0, destPoint.y);
		final regionWidth = Math.floor(Math.min(sourceRect.width, Math.min(sourceBitmapData.width - sx, width - dx)));
		final regionHeight = Math.floor(Math.min(sourceRect.height, Math.min(sourceBitmapData.height - sy, height - dy)));
		if (regionWidth <= 0 || regionHeight <= 0) return 0;
		final sourceX = Math.ceil(sx);
		final sourceY = Math.ceil(sy);
		final destinationX = Math.ceil(dx);
		final destinationY = Math.ceil(dy);
		var changed = 0;
		for (offsetY in 0...regionHeight)
		{
			for (offsetX in 0...regionWidth)
			{
				final source = sourceBitmapData.getPixel32(sourceX + offsetX, sourceY + offsetY);
				final masked = (__argbToFlight(source, false) & rgbaMask) ^ 0x80000000;
				if (matches(masked))
				{
					setPixel32(destinationX + offsetX, destinationY + offsetY, color);
					changed++;
				}
				else if (copySource) setPixel32(destinationX + offsetX, destinationY + offsetY, source);
			}
		}
		return changed;
	}

	public function unlock(changeRect:Rectangle = null):Void {}

	@:noCompletion private static function __argbToFlight(color:Int, premultiply:Bool):Int
	{
		var alpha = (color >>> 24) & 0xFF;
		var red = (color >>> 16) & 0xFF;
		var green = (color >>> 8) & 0xFF;
		var blue = color & 0xFF;
		if (premultiply && alpha != 0xFF)
		{
			red = __premultiplyComponent(red, alpha);
			green = __premultiplyComponent(green, alpha);
			blue = __premultiplyComponent(blue, alpha);
		}
		return (red << 24) | (green << 16) | (blue << 8) | alpha;
	}

	@:noCompletion private inline function __alphaAt(x:Int, y:Int):Int
	{
		return transparent ? (getPixel32(x, y) >>> 24) & 0xFF : 0xFF;
	}

	@:noCompletion private function __clipRectangle(value:Rectangle):Rectangle
	{
		var left = Std.int(Math.max(0, value.x));
		var top = Std.int(Math.max(0, value.y));
		var right = Std.int(Math.min(width, value.x + value.width));
		var bottom = Std.int(Math.min(height, value.y + value.height));
		return right <= left || bottom <= top ? null : new Rectangle(left, top, right - left, bottom - top);
	}

	@:noCompletion private static function __flightChannel(channel:BitmapDataChannel):#if (flight >= "0.6.0" && (hl || cpp)) Int #else Float #end
	{
		#if (flight >= "0.6.0" && ((js && flight_esm) || hl || cpp))
		return switch (channel)
		{
			case BitmapDataChannel.GREEN: 1;
			case BitmapDataChannel.BLUE: 2;
			case BitmapDataChannel.ALPHA: 3;
			default: 0;
		};
		#else
		return switch (channel)
		{
			case BitmapDataChannel.RED: FlightBitmap.ImageChannel.Red;
			case BitmapDataChannel.GREEN: FlightBitmap.ImageChannel.Green;
			case BitmapDataChannel.BLUE: FlightBitmap.ImageChannel.Blue;
			case BitmapDataChannel.ALPHA: FlightBitmap.ImageChannel.Alpha;
			default: FlightBitmap.ImageChannel.Red;
		};
		#end
	}

	@:noCompletion private static function __flightBlendMode(blendMode:OpenFLBlendMode):String
	{
		// HashLink's integer switch would otherwise dispatch null to ADD (zero).
		if (blendMode == null) return "Normal";
		return switch (blendMode)
		{
			case OpenFLBlendMode.ADD: "Add";
			case OpenFLBlendMode.DARKEN: "Darken";
			case OpenFLBlendMode.DIFFERENCE: "Difference";
			case OpenFLBlendMode.ERASE: "DestinationOut";
			case OpenFLBlendMode.HARDLIGHT: "HardLight";
			case OpenFLBlendMode.INVERT: "Invert";
			case OpenFLBlendMode.LIGHTEN: "Lighten";
			case OpenFLBlendMode.MULTIPLY: "Multiply";
			case OpenFLBlendMode.OVERLAY: "Overlay";
			case OpenFLBlendMode.SCREEN: "Screen";
			case OpenFLBlendMode.SUBTRACT: "Subtract";
			default: "Normal";
		};
	}

	@:noCompletion private static function __flightToArgb(color:Int, unpremultiply:Bool):Int
	{
		var red = (color >>> 24) & 0xFF;
		var green = (color >>> 16) & 0xFF;
		var blue = (color >>> 8) & 0xFF;
		var alpha = color & 0xFF;
		if (unpremultiply && alpha != 0 && alpha != 0xFF)
		{
			red = __unpremultiplyComponent(red, alpha);
			green = __unpremultiplyComponent(green, alpha);
			blue = __unpremultiplyComponent(blue, alpha);
		}
		return (alpha << 24) | (red << 16) | (green << 8) | blue;
	}

	@:noCompletion private inline function get___flightBitmap():FlightBitmapHandle
	{
		return __bitmap;
	}

	@:noCompletion private static function __toStraightBitmap(value:BitmapData, left:Int = 0, top:Int = 0, ?width:Int, ?height:Int):FlightBitmapHandle
	{
		width = width ?? value.width;
		height = height ?? value.height;
		var result = BitmapStorage.create(width, height, 0);
		#if (flight >= "0.6.0" && (hl || cpp || (js && flight_esm)))
		if (!value.readable || value.__bitmap == null || width <= 0 || height <= 0) return result;
		#if (openfl_flight_native_host && (hl || cpp))
		final source = FlightBitmap.createBitmapRegion(value.__bitmap, left, top, width, height);
		final destination = FlightBitmap.createBitmapRegion(result, 0, 0, width, height);
		if (FlightBitmap.tryTransferBitmapPixels(destination, source, "straight")) return result;
		#end
		final pixels = BitmapStorage.readRegion(value.__bitmap, left, top, width, height);
		if (BitmapStorage.isPremultiplied(value.__bitmap))
		{
			for (index in 0...width * height)
			{
				final offset = index * 4;
				final alpha = pixels.get(offset + 3);
				if (alpha == 0 || alpha == 0xFF) continue;
				pixels.set(offset, __unpremultiplyComponent(pixels.get(offset), alpha));
				pixels.set(offset + 1, __unpremultiplyComponent(pixels.get(offset + 1), alpha));
				pixels.set(offset + 2, __unpremultiplyComponent(pixels.get(offset + 2), alpha));
			}
		}
		BitmapStorage.writeRegion(result, new Rectangle(0, 0, width, height), pixels);
		#else
		for (y in 0...height)
		{
			for (x in 0...width)
			{
				BitmapStorage.write(result, x, y, __argbToFlight(value.getPixel32(left + x, top + y), false));
			}
		}
		#end
		return result;
	}

	@:noCompletion private function __writeStraightRegion(bitmap:FlightBitmapHandle, destination:Rectangle, ?source:Point):Void
	{
		if (!readable || __bitmap == null) return;
		final x = Std.int(destination.x);
		final y = Std.int(destination.y);
		final left = x < 0 ? 0 : x;
		final top = y < 0 ? 0 : y;
		final columns = Std.int(Math.min(width, x + Std.int(destination.width))) - left;
		final rows = Std.int(Math.min(height, y + Std.int(destination.height))) - top;
		if (columns <= 0 || rows <= 0) return;
		final sourceLeft = source == null ? left : Std.int(source.x) + left - x;
		final sourceTop = source == null ? top : Std.int(source.y) + top - y;
		#if (flight >= "0.6.0" && (hl || cpp || (js && flight_esm)))
		#if (openfl_flight_native_host && (hl || cpp))
		final sourceRegion = FlightBitmap.createBitmapRegion(bitmap, sourceLeft, sourceTop, columns, rows);
		final destinationRegion = FlightBitmap.createBitmapRegion(__bitmap, left, top, columns, rows);
		if (FlightBitmap.tryTransferBitmapPixels(destinationRegion, sourceRegion, transparent ? "premultiplied" : "opaque")) return;
		#end
		final pixels = BitmapStorage.readRegion(bitmap, sourceLeft, sourceTop, columns, rows);
		final premultiply = BitmapStorage.isPremultiplied(__bitmap);
		if (!transparent || premultiply)
		{
			for (index in 0...columns * rows)
			{
				final offset = index * 4;
				if (!transparent) pixels.set(offset + 3, 0xFF);
				else
				{
					final alpha = pixels.get(offset + 3);
					if (alpha == 0xFF) continue;
					pixels.set(offset, PixelAlpha.multiply(pixels.get(offset), alpha));
					pixels.set(offset + 1, PixelAlpha.multiply(pixels.get(offset + 1), alpha));
					pixels.set(offset + 2, PixelAlpha.multiply(pixels.get(offset + 2), alpha));
				}
			}
		}
		BitmapStorage.writeRegion(__bitmap, new Rectangle(left, top, columns, rows), pixels);
		#else
		for (row in 0...rows)
			for (column in 0...columns)
				setPixel32(left + column, top + row, __flightToArgb(BitmapStorage.read(bitmap, sourceLeft + column, sourceTop + row), false));
		#end
	}

	@:noCompletion private inline function get___bitmap():FlightBitmapHandle
	{
		#if lime
		if (__image != null && __image.version != __imageVersion) __writeImage();
		#end
		return __bitmapStorage;
	}

	@:noCompletion private inline function set___bitmap(value:FlightBitmapHandle):FlightBitmapHandle
	{
		return __bitmapStorage = value;
	}

	/** Writes edits made through image back to the bitmap; true when there were any. **/
	@:noCompletion private function __syncImage():Bool
	{
		#if lime
		if (__image != null && __image.version != __imageVersion)
		{
			__writeImage();
			return true;
		}
		#end
		return false;
	}

	#if lime
	@:noCompletion private function get_image():Image
	{
		if (!readable || __bitmapStorage == null || width <= 0 || height <= 0) return __image;
		// Edits made through the image come first, then the image is brought up to the bitmap
		__syncImage();
		if (__image == null)
		{
			#if sys
			// The storage stock BitmapData keeps on native targets
			final buffer = new lime.graphics.ImageBuffer(new lime.utils.UInt8Array(width * height * 4), width, height);
			buffer.format = lime.graphics.PixelFormat.BGRA32;
			buffer.premultiplied = true;
			__image = new Image(buffer, 0, 0, width, height);
			#else
			__image = new Image(null, 0, 0, width, height);
			#end
			__image.transparent = transparent;
			__readImage();
		}
		else if (__imageBitmapStorage != __bitmapStorage || __imageBitmapVersion != __storageVersion())
		{
			__readImage();
		}
		return __image;
	}

	@:noCompletion private inline function __storageVersion():Float
	{
		#if (openfl_flight_native_host && (hl || cpp))
		return FlightBitmap.getVersion(__bitmapStorage);
		#elseif js
		return __bitmapStorage.version;
		#else
		return 0;
		#end
	}

	// The image takes the bitmap's pixels
	@:noCompletion private function __readImage():Void
	{
		#if (sys && openfl_flight_native_host)
		if (__isRawImage(__image))
		{
			// Both hold premultiplied pixels, as stock's BGRA32 image does: copied as they are, red and blue swapped
			final w = Std.int(Math.min(width, __image.width));
			final h = Std.int(Math.min(height, __image.height));
			final pixels = BitmapStorage.readRegion(__bitmapStorage, 0, 0, w, h);
			final buffer = __image.buffer;
			final data = buffer.data;
			final stride = buffer.width * 4;
			for (y in 0...h)
			{
				var from = y * w * 4;
				var to = (y + __image.offsetY) * stride + __image.offsetX * 4;
				for (x in 0...w)
				{
					data[to] = pixels.get(from + 2);
					data[to + 1] = pixels.get(from + 1);
					data[to + 2] = pixels.get(from);
					data[to + 3] = pixels.get(from + 3);
					from += 4;
					to += 4;
				}
			}
			__image.dirty = true;
			__image.version++;
			__markImageSynced();
			return;
		}
		#end
		// First, as in __writeImage: getPixels reads __bitmap, whose getter would otherwise write an image whose version
		// moved (a new image's transparent setter moves it) back over the bitmap before reading it
		__imageVersion = __image.version;
		final pixels = getPixels(rect);
		__image.setPixels(__image.rect, (pixels : haxe.io.Bytes), lime.graphics.PixelFormat.ARGB32, lime.system.Endian.BIG_ENDIAN);
		__markImageSynced();
	}

	// The bitmap takes the image's pixels
	@:noCompletion private function __writeImage():Void
	{
		// First, so the bitmap reads below don't write the image back again
		__imageVersion = __image.version;
		#if (sys && openfl_flight_native_host)
		if (__isRawImage(__image))
		{
			__writeRawImage(__image);
			__markImageSynced();
			return;
		}
		#end
		final pixels = __image.getPixels(__image.rect, lime.graphics.PixelFormat.ARGB32, lime.system.Endian.BIG_ENDIAN);
		final bytes = ByteArray.fromBytes(pixels);
		bytes.endian = Endian.BIG_ENDIAN;
		setPixels(new Rectangle(0, 0, Math.min(width, __image.width), Math.min(height, __image.height)), bytes);
		__markImageSynced();
	}

	#if (sys && openfl_flight_native_host)
	// An image holding premultiplied BGRA32 bytes, the storage stock BitmapData keeps on native targets
	@:noCompletion private static inline function __isRawImage(image:Image):Bool
	{
		final buffer = image.buffer;
		return buffer != null && buffer.data != null && buffer.format == lime.graphics.PixelFormat.BGRA32 && buffer.premultiplied
			&& buffer.bitsPerPixel == 32;
	}

	@:noCompletion private function __writeRawImage(image:Image):Void
	{
		final w = Std.int(Math.min(width, image.width));
		final h = Std.int(Math.min(height, image.height));
		if (w <= 0 || h <= 0) return;
		final buffer = image.buffer;
		final data = buffer.data;
		final stride = buffer.width * 4;
		final pixels = haxe.io.Bytes.alloc(w * h * 4);
		for (y in 0...h)
		{
			var from = (y + image.offsetY) * stride + image.offsetX * 4;
			var to = y * w * 4;
			for (x in 0...w)
			{
				pixels.set(to, data[from + 2]);
				pixels.set(to + 1, data[from + 1]);
				pixels.set(to + 2, data[from]);
				pixels.set(to + 3, data[from + 3]);
				from += 4;
				to += 4;
			}
		}
		BitmapStorage.writeRegion(__bitmapStorage, new Rectangle(0, 0, w, h), pixels);
	}
	#end

	@:noCompletion private inline function __markImageSynced():Void
	{
		__imageVersion = __image.version;
		__imageBitmapStorage = __bitmapStorage;
		__imageBitmapVersion = __storageVersion();
	}

	// fromImage: the image becomes this bitmap's image, already holding the same pixels
	@:noCompletion private function __adoptImage(value:Image):Void
	{
		__image = value;
		__markImageSynced();
	}
	#else
	@:noCompletion private function get_image():Dynamic
	{
		return null;
	}
	#end

	@:noCompletion private function __replaceBitmap(bitmap:FlightBitmapHandle):Void
	{
		BitmapStorage.dispose(__bitmap);
		__bitmap = bitmap;
		__textureVersion = null;
		#if openfl_flight_native_host
		__nativeBitmapGeneration++;
		__fullFillVersion = null;
		#end
		if (bitmap != null)
			for (sprite in __bitmapUsers.copy()) sprite.__syncBitmapData();
	}

	#if (flight >= "0.6.0" && (hl || cpp || (js && flight_esm)))
	/** Whether BitmapData.draw of a display object has no scene renderer to fall back on. **/
	@:noCompletion private static inline function __usePortableDraw():Bool
	{
		#if (openfl_portable_draw || (openfl_flight_native_host && (hl || cpp)))
		// Native capture reaches this only after the Cairo path declines the tree.
		return true;
		#elseif openfl_flight_web
		return js.Syntax.code("typeof document === 'undefined'");
		#else
		return false;
		#end
	}

	// The browser tries the portable path first and captures through the scene renderer what it refuses.
	@:noCompletion private static inline function __portableDrawFirst():Bool
	{
		#if openfl_flight_web
		return true;
		#else
		return false;
		#end
	}
	#end

	@:noCompletion private function __drawDisplayObject(source:DisplayObject, matrix:Matrix, smoothing:Bool):BitmapData
	{
		// In the browser the portable path has already declined this tree, so the scene renderer captures it.
		#if !(openfl_flight_web && flight >= "0.6.0")
		var flattened = BitmapStorage.create(width, height, 0);
		if (__drawBitmapDisplayTree(flattened, source, matrix == null ? new Matrix() : matrix, 1, smoothing, false))
		{
			var result = new BitmapData(width, height, true, 0);
			#if (flight >= "0.6.0" && (hl || cpp))
			flight.Bitmap.convertBitmapAlphaType(flattened, flight.AlphaType.Premultiplied);
			result.__replaceBitmap(flattened);
			#else
			var premultiplied = new FlightUInt8ClampedArray(flattened.data.length);
			FlightBitmap.premultiplyBitmapPixels(premultiplied, flattened.data, flattened.data.length);
			FlightBitmap.writeBitmapPixels(FlightBitmap.createBitmapRegion(result.__bitmap), premultiplied);
			#end
			return result;
		}
		BitmapStorage.dispose(flattened);
		#end

		#if openfl_flight_web
		if (width == 0 || height == 0 || source.__flightNode == null || js.Syntax.code("typeof document === 'undefined'")) return null;
		source.__syncFlightNode();
		final text = Std.downcast(source, openfl.text.TextField);
		// Rasterizing simple text on Canvas avoids a synchronous WebGL readback for each draw.
		var canvasText = text != null && !text.selectable && text.type == openfl.text.TextFieldType.DYNAMIC
			&& source.__filters == null && source.__mask == null && source.__scrollRect == null && !source.cacheAsBitmap
			&& !source.hasEventListener(openfl.events.RenderEvent.RENDER_OPENGL);
		if (!canvasText && !__captureWithoutWebGl
			&& (__captureFrame == null || __captureFrame.context == null || __captureFrame.context.isContextLost()))
		{
			if (__captureFrame != null) __captureFrame.close();
			__captureCanvas = Browser.document.createCanvasElement();
			try
			{
				__captureFrame = new FlightWebFrame(__captureCanvas, {contextAttributes: {preserveDrawingBuffer: true}}, null, null, true);
			}
			catch (_:Dynamic)
			{
				// As the Stage does, capture with the canvas renderer when the browser gives no WebGL context.
				__captureFrame = null;
				__captureWithoutWebGl = true;
			}
		}
		if (__captureWithoutWebGl) canvasText = true;
		if (canvasText)
		{
			if (__textCaptureFrame == null)
			{
				__textCaptureCanvas = Browser.document.createCanvasElement();
				__textCaptureCanvas.getContext2d({willReadFrequently: true});
				__textCaptureFrame = new FlightWebAlternateFrame(__textCaptureCanvas, null, _ -> {});
			}
			if (__textCaptureCanvas.width != width) __textCaptureCanvas.width = width;
			if (__textCaptureCanvas.height != height) __textCaptureCanvas.height = height;
			__textCaptureFrame.canvasState.allowSmoothing = smoothing;
		}
		else
		{
			if (__captureCanvas.width != width) __captureCanvas.width = width;
			if (__captureCanvas.height != height) __captureCanvas.height = height;
			__captureFrame.setSmoothing(smoothing);
		}
		// As in Flash, draw the source in its own space: its node is placed at the identity (keeping its
		// scrollRect) for the capture rather than through the inverse of its transform, so a source scaled
		// to 0 still draws. restoreNode puts its transform back.
		var transform = matrix == null ? new Matrix() : matrix.clone();
		// Flight's visibility test treats two zero diagonal terms as zero scale.
		// An invertible quarter-turn can have the same diagonal.
		if (transform.a == 0 && transform.d == 0 && transform.b * transform.c != 0)
			transform.a = transform.d = 2.220446049250313e-16;
		var node = source.__flightNode;
		final scrollRect = source.__scrollRect;
		FlightNode.setNodeLocalMatrix(cast node, cast new Matrix(1, 0, 0, 1, scrollRect == null ? 0 : -scrollRect.x, scrollRect == null ? 0 : -scrollRect.y));
		var adjustments = FlightNode.getNodeColorAdjustments(node);
		var discardColor = __hasLocalColorTransform(source) && adjustments != null && adjustments.length > 0;
		// DisplayObject installs its own color transform before filter adjustments.
		if (discardColor) FlightNode.setNodeColorAdjustments(node, adjustments.length == 1 ? null : adjustments.slice(1));
		node.visible = true;
		node.alpha = 1;
		FlightNode.invalidateNodeAppearance(node);
		function restoreNode():Void
		{
			if (discardColor) FlightNode.setNodeColorAdjustments(node, adjustments);
			source.__syncFlightNode();
		}
		var capture:FlightWebCaptureState = null;
		try
		{
			capture = new FlightWebCaptureState(source, smoothing);
			if (canvasText) __textCaptureFrame.render(node, null, cast transform);
			else __captureFrame.render(node, 0, function():Void {
				var gl = __captureFrame.context;
				gl.clearColor(0, 0, 0, 0);
				gl.clear(WebGL2RenderingContext.COLOR_BUFFER_BIT);
			}, cast transform, source);
		}
		catch (error:Dynamic)
		{
			if (capture != null) capture.restore();
			restoreNode();
			throw error;
		}
		capture.restore();
		restoreNode();
		final captured = fromCanvas(canvasText ? __textCaptureCanvas : __captureCanvas);
		if (captured != null && source.cacheAsBitmap && source.opaqueBackground != null) __fillCacheBackground(captured, source, matrix);
		return captured;
		#else
		return null;
		#end
	}

	private static inline function __hasLocalColorTransform(source:DisplayObject):Bool
	{
		return source.__objectTransform != null && !(@:privateAccess source.__objectTransform.__colorTransform.__isDefault(false));
	}

	#if openfl_flight_web
	/**
		Paints a drawn cacheAsBitmap source's opaqueBackground under its capture. The capture renders the cache root as
		content, while Flash draws its cache: the background fills the cache's own rectangle, its bounds plus one pixel
		rounded out, as the portable path's cache does (PortableBitmapDraw.drawCache).
	**/
	@:noCompletion private static function __fillCacheBackground(captured:BitmapData, source:DisplayObject, matrix:Matrix):Void
	{
		final placement = matrix == null ? new Matrix() : matrix;
		// Rotated and skewed caches cover a rotated rectangle, which the capture's own pixels cannot place
		if (placement.b != 0 || placement.c != 0) return;
		final basis = placement.clone();
		basis.tx = basis.ty = 0;
		final bounds = new Rectangle();
		source.__getFilterBounds(bounds, basis);
		final left = (bounds.x > 0 ? Math.ceil(bounds.x) : Math.floor(bounds.x)) + Math.round(placement.tx);
		final top = (bounds.y > 0 ? Math.ceil(bounds.y) : Math.floor(bounds.y)) + Math.round(placement.ty);
		final area = new Rectangle(left, top, Math.ceil(bounds.width + 1), Math.ceil(bounds.height + 1)).intersection(captured.rect);
		if (area.isEmpty()) return;
		final background = new BitmapData(Std.int(area.width), Std.int(area.height), true, 0xFF000000 | source.opaqueBackground);
		background.copyPixels(captured, area, new Point(), null, null, true);
		captured.copyPixels(background, background.rect, new Point(area.x, area.y));
		background.dispose();
	}
	#end

	#if cpp @:unreflective #end
	@:noCompletion private function __drawBitmapDisplayTree(destination:FlightBitmapHandle, source:DisplayObject, parentMatrix:Matrix, parentAlpha:Float,
			smoothing:Bool, includeLocalTransform:Bool = true):Bool
	{
		if (source == null) return true;
		if (includeLocalTransform && (!source.__visible || source.__alpha <= 0)) return true;
		if (source.__graphics != null) return false;
		// Anything this flattener cannot reproduce refuses the whole tree instead of being skipped.
		if (Std.isOfType(source, openfl.media.Video) || Std.isOfType(source, openfl.text.TextField) || Std.isOfType(source, Tilemap)
			|| Std.isOfType(source, SimpleButton) || source.__scrollRect != null || source.__filters != null
			|| (source.cacheAsBitmap && source.opaqueBackground != null)
			|| source.__mask != null || (includeLocalTransform && source.__isMask)
			|| (includeLocalTransform && __hasLocalColorTransform(source))) return false;
		#if !openfl_flight_web
		// Without a scene renderer to fall back on, backgrounds and group blends are refused too.
		if (source.opaqueBackground != null || source.cacheAsBitmap || (source.__children != null && source.__blendMode != null
			&& source.__blendMode != OpenFLBlendMode.NORMAL)) return false;
		#end
		var transform = parentMatrix.clone();
		if (includeLocalTransform)
		{
			transform = source.__transform.clone();
			transform.concat(parentMatrix);
		}
		var alpha = includeLocalTransform ? parentAlpha * source.__alpha : parentAlpha;

		if (Std.isOfType(source, Bitmap))
		{
			var bitmap:Bitmap = cast source;
			if (bitmap.__bitmapData == null || bitmap.__bitmapData.__bitmap == null) return true;
			#if openfl_flight_web
			if ((transform.a != 1 || transform.b != 0 || transform.c != 0 || transform.d != 1
				|| transform.tx != Math.floor(transform.tx) || transform.ty != Math.floor(transform.ty))
				&& js.Syntax.code("typeof document !== 'undefined'")) return false;
			#end
			var inverse = transform.clone();
			inverse.invert();
			var transformed = BitmapStorage.create(width, height, 0);
			var bitmapSource = __toStraightBitmap(bitmap.__bitmapData);
			FlightBitmap.transformBitmap(FlightBitmap.createBitmapRegion(transformed), FlightBitmap.createBitmapRegion(bitmapSource),
				[inverse.a, inverse.b, inverse.c, inverse.d, inverse.tx, inverse.ty], "transparent", smoothing && bitmap.smoothing ? "bilinear" : "nearest");
			BitmapStorage.dispose(bitmapSource);
			if (alpha < 1)
			{
				var faded = BitmapStorage.create(width, height, 0);
				FlightBitmap.applyBitmapColorScaleBias(FlightBitmap.createBitmapRegion(faded, 0, 0, width, height),
					FlightBitmap.createBitmapRegion(transformed, 0, 0, width, height), {
					redScale: 1.0,
					greenScale: 1.0,
					blueScale: 1.0,
					alphaScale: alpha,
					redBias: 0.0,
					greenBias: 0.0,
					blueBias: 0.0,
					alphaBias: 0.0
				});
				BitmapStorage.dispose(transformed);
				transformed = faded;
			}
			FlightBitmap.compositeBitmapRegion(FlightBitmap.createBitmapRegion(destination), FlightBitmap.createBitmapRegion(transformed),
				__flightBlendMode(source.__blendMode));
			BitmapStorage.dispose(transformed);
			return true;
		}

		if (source.__children != null)
		{
			for (child in source.__children)
			{
				if (!__drawBitmapDisplayTree(destination, child, transform, alpha, smoothing)) return false;
			}
		}
		return true;
	}

	@:noCompletion private static function __premultiplyComponent(component:Int, alpha:Int):Int
	{
		if (alpha == 0) return 0;
		if (alpha == 0xFF) return component;
		// Rounded to the nearest, as Lime 8.4.0 premultiplies
		return lime._internal.flight.PixelAlpha.multiply(component, alpha);
	}

	#if (openfl_flight_native_host || (lime_cffi && !js))
	private static function __premultiplyNativePixel(pixel:Int):Int
	{
		// Lime 8.4.0's native fill and image filtering round each channel to the nearest
		final alpha = pixel & 0xFF;
		if (alpha == 0) return 0;
		if (alpha == 0xFF) return pixel;
		final red = lime._internal.flight.PixelAlpha.multiply(pixel >>> 24, alpha);
		final green = lime._internal.flight.PixelAlpha.multiply(pixel >>> 16 & 0xFF, alpha);
		final blue = lime._internal.flight.PixelAlpha.multiply(pixel >>> 8 & 0xFF, alpha);
		return (red << 24) | (green << 16) | (blue << 8) | alpha;
	}
	#end

	@:noCompletion private static inline function __mergeComponent(source:Int, destination:Int, multiplier:UInt):Int
	{
		return Std.int(((source * multiplier) + (destination * (256 - multiplier))) / 256);
	}

	@:noCompletion private static inline function __colorMatrixComponent(matrix:Array<Float>, offset:Int, red:Int, green:Int, blue:Int, alpha:Int):Int
	{
		return Std.int(Math.max(0,
			Math.min(255, matrix[offset] * red + matrix[offset + 1] * green + matrix[offset + 2] * blue + matrix[offset + 3] * alpha + matrix[offset + 4])));
	}

	@:noCompletion private static function __unpremultiplyComponent(component:Int, alpha:Int):Int
	{
		// Rounded to the nearest, as Lime 8.4.0's RGBA reader unmultiplies
		return lime._internal.flight.PixelAlpha.unmultiply(component, alpha);
	}

	@:noCompletion private function __wholeRegion(rect:Rectangle, left:Int, top:Int, regionWidth:Int, regionHeight:Int):Bool
	{
		return rect.x == left && rect.y == top && rect.width == regionWidth && rect.height == regionHeight && left >= 0 && top >= 0
			&& regionWidth > 0 && regionHeight > 0 && left + regionWidth <= width && top + regionHeight <= height;
	}

	@:noCompletion private function __getBounds(rect:Rectangle, matrix:Matrix):Void {}

	@:noCompletion private function __update(transformOnly:Bool, updateChildren:Bool):Void {}

	@:noCompletion private function __updateTransforms(overrideTransform:Matrix = null):Void {}

	@:noCompletion private static function __toFlightColor(color:UInt):UInt
	{
		return ((color & 0xFFFFFF) << 8) | (color >>> 24);
	}
}
#else
typedef BitmapData = flash.display.BitmapData;
#end
