package openfl.display._internal;

/** Reproduces the byte-oriented StackBlur used by Lime 8.3.2 bitmap filters. **/
@:noCompletion
class BitmapFilterBlur
{
	public static function apply(pixels:Array<Int>, width:Int, height:Int, blurX:Float, blurY:Float, quality:Int):Void
	{
		var radiusX = Math.round(blurX) >> 1;
		var radiusY = Math.round(blurY) >> 1;
		if (width <= 0 || height <= 0 || radiusX < 0 || radiusY < 0) return;
		var iterations = Std.int(Math.max(1, Math.min(3, quality)));
		for (pass in 0...iterations)
		{
			blurAxis(pixels, height, width, width, 1, Std.int(Math.min(256, radiusX)), true, false);
			blurAxis(pixels, width, height, 1, width, Std.int(Math.min(256, radiusY)), false, pass == iterations - 1);
		}
	}

	private static function blurAxis(pixels:Array<Int>, lines:Int, length:Int, lineStride:Int, pixelStride:Int, radius:Int,
			horizontal:Bool, finalPass:Bool):Void
	{
		final diameter = radius * 2 + 1;
		final ring = [for (_ in 0...diameter) 0];
		var shift = 0;
		while ((1 << (shift + 1)) <= diameter * 512) shift++;
		final multiplier = Std.int(((1 << shift) + diameter - 1) / diameter);
		for (line in 0...lines)
		{
			final start = line * lineStride;
			final first = pixels[start];
			var red = (first >>> 24) * (radius + 1);
			var green = (first >>> 16 & 0xFF) * (radius + 1);
			var blue = (first >>> 8 & 0xFF) * (radius + 1);
			var alpha = (first & 0xFF) * (radius + 1);

			// Lime primes one additional ring slot on the horizontal pass.
			final initialSlots = radius + (horizontal ? 2 : 1);
			for (position in 0...initialSlots) ring[position % diameter] = first;
			var slot = initialSlots % diameter;
			for (position in 1...radius + 1)
			{
				var sample = position < length ? position : length - 1;
				if (!horizontal && sample == 0) sample = 1;
				var pixel = read(pixels, start + sample * pixelStride);
				ring[slot] = pixel;
				slot = (slot + 1) % diameter;
				red += pixel >>> 24;
				green += pixel >>> 16 & 0xFF;
				blue += pixel >>> 8 & 0xFF;
				alpha += pixel & 0xFF;
			}

			slot = 0;
			for (position in 0...length)
			{
				final a = (alpha * multiplier) >>> shift;
				var r = (red * multiplier) >>> shift;
				var g = (green * multiplier) >>> shift;
				var b = (blue * multiplier) >>> shift;
				if (!horizontal && a == 0) r = g = b = 0;
				else if (finalPass)
				{
					final scale = 255.0 / a;
					r = Std.int(Math.min(255, r * scale));
					g = Std.int(Math.min(255, g * scale));
					b = Std.int(Math.min(255, b * scale));
				}
				pixels[start + position * pixelStride] = ((r & 0xFF) << 24) | ((g & 0xFF) << 16) | ((b & 0xFF) << 8) | (a & 0xFF);

				final next = Std.int(Math.min(length - 1, position + radius + 1));
				final incoming = read(pixels, start + next * pixelStride);
				final outgoing = ring[slot];
				ring[slot] = incoming;
				slot = (slot + 1) % diameter;
				red += (incoming >>> 24) - (outgoing >>> 24);
				green += (incoming >>> 16 & 0xFF) - (outgoing >>> 16 & 0xFF);
				blue += (incoming >>> 8 & 0xFF) - (outgoing >>> 8 & 0xFF);
				alpha += (incoming & 0xFF) - (outgoing & 0xFF);
			}
		}
	}

	private static inline function read(pixels:Array<Int>, index:Int):Int
	{
		return index < pixels.length ? pixels[index] : 0;
	}
}
