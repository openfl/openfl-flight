package openfl.display._internal;

#if (flight >= "0.6.0" && (hl || cpp || (js && flight_esm)))
import haxe.io.FPHelper;
import openfl.display.BitmapData;
import openfl.display.DisplayObject;
import openfl.filters.BevelFilter;
import openfl.filters.BitmapFilter;
import openfl.filters.ColorMatrixFilter;
import openfl.filters.ConvolutionFilter;
import openfl.filters.BlurFilter;
import openfl.filters.DisplacementMapFilter;
import openfl.filters.DropShadowFilter;
import openfl.filters.GlowFilter;
import openfl.filters.ShaderFilter;
import openfl.geom.ColorTransform;
import openfl.geom.Matrix;
import openfl.geom.Point;

/** Observes the inputs a display-object cache reads, so the cache can be rebuilt when they change. **/
interface DisplayFilterRecorder
{
	function recordColorMatrix(filter:ColorMatrixFilter):Void;
	function recordConvolution(filter:ConvolutionFilter, revision:FlightCairoConvolution):Void;
	function recordBevel(filter:BevelFilter, revision:FlightCairoBevel):Void;
	function recordGlowShadow(filter:BitmapFilter, revision:FlightCairoGlowShadow):Void;
	function recordAppliedFilter(filter:BitmapFilter):Void;
	#if openfl_flight_native_host
	function recordDisplacement(filter:DisplacementMapFilter):Void;
	#end
}

/**
	The software display-object cache steps shared by the native Cairo
	renderer and the portable BitmapData.draw path: the filter chain and the
	color transform OpenFL applies to a cache.
**/
@:noCompletion
@:access(openfl.display.BitmapData)
@:access(openfl.display.DisplayObject)
@:access(openfl.filters.ColorMatrixFilter)
@:access(openfl.geom.ColorTransform)
@:access(openfl.geom.Transform)
@:access(openfl.filters.BitmapFilter)
class DisplayFilterChain
{
	public static inline function isPassThroughFilter(filter:BitmapFilter):Bool
	{
		return filter is ShaderFilter || Type.getClass(filter) == BitmapFilter;
	}

	/**
		Applies `source`'s filters to its cache `bitmap`. `artworkWidth` and
		`artworkHeight` exclude the cache's extra padding.
	**/
	public static function apply(bitmap:BitmapData, source:DisplayObject, basis:Matrix, left:Int, top:Int, ratio:Float, artworkWidth:Int,
			artworkHeight:Int, ?recorder:DisplayFilterRecorder):Void
	{
		final origin = new Point();
		final localColor = source.__objectTransform?.__colorTransform;
		final prepareOriginal = localColor == null || localColor.__isDefault(false) ? null : (original:BitmapData) -> transformColors(original, localColor);
		for (filter in source.__filters)
		{
			// The base filter and custom shader filters preserve their input in OpenFL's Cairo filter chain.
			if (isPassThroughFilter(filter)) continue;
			final colorMatrix = Std.downcast(filter, ColorMatrixFilter);
			if (colorMatrix != null)
			{
				recorder?.recordColorMatrix(colorMatrix);
				if (!colorMatrix.__hasFlightMatrix()) continue;
			}
			final bevel = Std.downcast(filter, BevelFilter);
			if (bevel != null)
			{
				final effect = new FlightCairoBevel(bevel);
				recorder?.recordBevel(bevel, effect);
				effect.apply(bitmap, prepareOriginal);
				continue;
			}
			final glowShadow = FlightCairoGlowShadow.fromFilter(filter);
			if (glowShadow != null)
			{
				recorder?.recordGlowShadow(filter, glowShadow);
				if (glowShadow.apply(bitmap, prepareOriginal)) continue;
			}
			final convolution = Std.downcast(filter, ConvolutionFilter);
			if (convolution != null)
			{
				final kernel = new FlightCairoConvolution(convolution);
				recorder?.recordConvolution(convolution, kernel);
				kernel.apply(bitmap, artworkWidth, artworkHeight);
				continue;
			}
			#if openfl_flight_native_host
			final displacement = Std.downcast(filter, DisplacementMapFilter);
			if (displacement != null)
			{
				recorder?.recordDisplacement(displacement);
				// Exclude Cairo's extra cache padding from the displacement sampling area.
				FlightCairoDisplacement.apply(bitmap, displacement, basis, left, top, ratio, artworkWidth, artworkHeight);
				continue;
			}
			#end
			if (!applyCacheKernel(bitmap, filter, localColor)) bitmap.__applyFilter(bitmap, bitmap.rect, origin, filter, prepareOriginal);
			recorder?.recordAppliedFilter(filter);
		}
	}

	/**
		Blurs, outer glows and outer drop shadows of a whole cache, as the
		native OpenFL 9.5.2 reference filters a cache image: the blur reads
		the raw premultiplied bytes (or truncated straight copies when the
		shadow is offset), and each written pixel goes through Lime's native
		premultiply. Shared by every target so caches match across them.
	**/
	private static function applyCacheKernel(bitmap:BitmapData, filter:BitmapFilter, localColor:ColorTransform):Bool
	{
		final width = bitmap.width;
		final height = bitmap.height;
		var offsetX = 0;
		var offsetY = 0;
		var blurX:Float, blurY:Float, quality:Int;
		var color:Null<Int> = null;
		var alpha = 1.0;
		final blur = Std.downcast(filter, BlurFilter);
		final glow = Std.downcast(filter, GlowFilter);
		final shadow = Std.downcast(filter, DropShadowFilter);
		if (blur != null)
		{
			blurX = blur.blurX;
			blurY = blur.blurY;
			quality = blur.quality;
		}
		else if (glow != null)
		{
			blurX = glow.blurX;
			blurY = glow.blurY;
			quality = glow.quality;
			color = glow.color;
			alpha = glow.alpha;
		}
		else if (shadow != null)
		{
			final radians = shadow.angle * Math.PI / 180;
			offsetX = Std.int(shadow.distance * Math.cos(radians));
			offsetY = Std.int(shadow.distance * Math.sin(radians));
			blurX = shadow.blurX;
			blurY = shadow.blurY;
			quality = shadow.quality;
			color = shadow.color;
			alpha = shadow.alpha;
		}
		else
			return false;

		final source = FlightCairoFilterPixels.read(bitmap);
		final result = blurCache(source, width, height, offsetX, offsetY, blurX, blurY, quality);
		if (color != null)
		{
			final rgb = color & 0xFFFFFF;
			for (index in 0...width * height)
			{
				result[index] = premultiplyNative((rgb << 8) | Std.int(Math.max(0, Math.min(255, Math.floor((result[index] & 0xFF) * alpha)))));
			}
		}
		final pixels = haxe.io.Bytes.alloc(width * height * 4);
		for (index in 0...width * height)
		{
			final pixel = result[index];
			pixels.set(index * 4, pixel >>> 24);
			pixels.set(index * 4 + 1, (pixel >>> 16) & 0xFF);
			pixels.set(index * 4 + 2, (pixel >>> 8) & 0xFF);
			pixels.set(index * 4 + 3, pixel & 0xFF);
		}
		if (filter.__preserveObject && color != null)
		{
			final original = source.sub(0, source.length);
			if (localColor != null && !localColor.__isDefault(false)) transformPixels(original, localColor);
			// The reference composites the preserved artwork over the effect with rounded channels.
			var offset = 0;
			while (offset < pixels.length)
			{
				final inverseAlpha = 255 - original.get(offset + 3);
				for (channel in 0...4)
					pixels.set(offset + channel, original.get(offset + channel) + Std.int(Math.round(pixels.get(offset + channel) * inverseAlpha / 255)));
				offset += 4;
			}
		}
		FlightCairoFilterPixels.write(bitmap, pixels);
		return true;
	}

	// The native reference blur of a whole image into a new one at (offsetX, offsetY), as packed premultiplied RGBA.
	private static function blurCache(source:haxe.io.Bytes, width:Int, height:Int, offsetX:Int, offsetY:Int, blurX:Float, blurY:Float,
			quality:Int):Array<Int>
	{
		final clippedX = Std.int(Math.min(0, offsetX));
		final clippedY = Std.int(Math.min(0, offsetY));
		final x = -clippedX;
		final y = -clippedY;
		final dx = Std.int(Math.max(0, offsetX));
		final dy = Std.int(Math.max(0, offsetY));
		final copyWidth = Std.int(Math.min(width, width - offsetX) + clippedX);
		final copyHeight = Std.int(Math.min(height, height - offsetY) + clippedY);
		final pixels = [for (_ in 0...width * height) 0];
		if (copyWidth <= 0 || copyHeight <= 0) return pixels;
		// Lime's full-image native copy preserves the raw premultiplied bytes during blur.
		final rawCopy = offsetX == 0 && offsetY == 0;
		for (row in 0...copyHeight)
		{
			for (column in 0...copyWidth)
			{
				final offset = ((y + row) * width + x + column) * 4;
				final pixel = (source.get(offset) << 24) | (source.get(offset + 1) << 16) | (source.get(offset + 2) << 8) | source.get(offset + 3);
				pixels[(dy + row) * width + dx + column] = rawCopy ? pixel : unpremultiplyCopy(pixel);
			}
		}
		// As Lime 8.4.0's gaussianBlur, the clipped copy rectangle is blurred as an image of its own where it
		// lands (Lime 8.3.2 blurred the buffer's first copyWidth * copyHeight pixels instead)
		final part = [for (row in 0...copyHeight) for (column in 0...copyWidth) pixels[(dy + row) * width + dx + column]];
		BitmapFilterBlur.apply(part, copyWidth, copyHeight, blurX, blurY, quality);
		for (row in 0...copyHeight)
			for (column in 0...copyWidth)
				pixels[(dy + row) * width + dx + column] = part[row * copyWidth + column];
		for (index in 0...pixels.length)
			pixels[index] = premultiplyNative(pixels[index]);
		return pixels;
	}

	private static function unpremultiplyCopy(pixel:Int):Int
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

	private static function premultiplyNative(pixel:Int):Int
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

	/** Applies a color transform the way Lime's native image operation does, on premultiplied pixels. **/
	public static function transformColors(bitmap:BitmapData, transform:ColorTransform):Void
	{
		final pixels = FlightCairoFilterPixels.read(bitmap);
		transformPixels(pixels, transform);
		FlightCairoFilterPixels.write(bitmap, pixels);
	}

	public static function transformPixels(pixels:haxe.io.Bytes, transform:ColorTransform):Void
	{
		final red = colorTable(transform.redMultiplier, transform.redOffset);
		final green = colorTable(transform.greenMultiplier, transform.greenOffset);
		final blue = colorTable(transform.blueMultiplier, transform.blueOffset);
		final alpha = colorTable(transform.alphaMultiplier, transform.alphaOffset);
		alpha[0] = 0;
		var offset = 0;
		while (offset < pixels.length)
		{
			final sourceAlpha = pixels.get(offset + 3);
			final opacity = alpha[sourceAlpha];
			final inverseAlpha = sourceAlpha == 0 ? 0 : 255.0 / sourceAlpha;
			pixels.set(offset, premultiplyColor(red[unpremultiplyColor(pixels.get(offset), inverseAlpha)], opacity));
			pixels.set(offset + 1, premultiplyColor(green[unpremultiplyColor(pixels.get(offset + 1), inverseAlpha)], opacity));
			pixels.set(offset + 2, premultiplyColor(blue[unpremultiplyColor(pixels.get(offset + 2), inverseAlpha)], opacity));
			pixels.set(offset + 3, opacity);
			offset += 4;
		}
	}

	private static inline function unpremultiplyColor(channel:Int, inverseAlpha:Float):Int
	{
		// Lime truncates straight channels during a color transform. Public pixel reads round them.
		return Std.int(Math.min(255, channel * inverseAlpha));
	}

	private static inline function premultiplyColor(channel:Int, alpha:Int):Int
	{
		// Lime's native color transform quantizes the premultiplied result on the (alpha + 1) boundary.
		return Std.int((channel * (alpha + 1) - 1) / 255);
	}

	private static function colorTable(multiplier:Float, offset:Float):Array<Int>
	{
		final singleMultiplier = FPHelper.i32ToFloat(FPHelper.floatToI32(multiplier));
		// Cairo's color matrix expands the normalized offset in single precision before flooring the channel.
		final normalizedOffset = FPHelper.i32ToFloat(FPHelper.floatToI32(offset / 255));
		final singleOffset = FPHelper.i32ToFloat(FPHelper.floatToI32(normalizedOffset * 255));
		return [for (i in 0...256) Math.floor(Math.max(0, Math.min(255, i * singleMultiplier + singleOffset)))];
	}
}
#end
