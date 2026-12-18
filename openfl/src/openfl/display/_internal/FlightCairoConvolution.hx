package openfl.display._internal;

#if (flight >= "0.6.0" && (hl || cpp || (js && flight_esm)))
import haxe.io.Bytes;
import openfl.display.BitmapData;
import openfl.filters.BitmapFilter;
import openfl.filters.ConvolutionFilter;

/**
	Snapshots and applies a Flash convolution kernel on the CPU, for the native display-list caches and
	`BitmapData.applyFilter`. Flash sums `matrixX` by `matrixY` neighbors in row-major order from the top
	left, divides by `divisor` (0 acts as 1), adds `bias` in channel units, and samples outside the image
	as the nearest edge pixel when `clamp` is set or as `color` and `alpha` otherwise.
	[AIR ConvolutionFilter](https://airsdk.dev/reference/actionscript/3.0/flash/filters/ConvolutionFilter.html)
**/
@:noCompletion
class FlightCairoConvolution
{
	public static inline final MAX_SIZE = 15;

	private final matrixX:Int;
	private final matrixY:Int;
	private final matrix:Array<Float>;
	private final divisor:Float;
	private final bias:Float;
	private final preserveAlpha:Bool;
	private final clamp:Bool;
	private final edgeColor:Int;

	public function new(filter:ConvolutionFilter)
	{
		matrixX = size(filter.matrixX);
		matrixY = size(filter.matrixY);
		matrix = kernel(filter.matrix, matrixX, matrixY);
		divisor = normalizedDivisor(filter.divisor);
		bias = finite(filter.bias);
		preserveAlpha = filter.preserveAlpha;
		clamp = filter.clamp;
		edgeColor = Std.int(BitmapFilter.__flightColor(filter.color, finite(filter.alpha)));
	}

	public function hasChanged(filter:ConvolutionFilter):Bool
	{
		if (matrixX != size(filter.matrixX) || matrixY != size(filter.matrixY)) return true;
		final next = kernel(filter.matrix, matrixX, matrixY);
		if ((next == null) != (matrix == null)) return true;
		if (divisor != normalizedDivisor(filter.divisor) || bias != finite(filter.bias) || preserveAlpha != filter.preserveAlpha
			|| clamp != filter.clamp || edgeColor != Std.int(BitmapFilter.__flightColor(filter.color, finite(filter.alpha)))) return true;
		if (matrix != null)
			for (i in 0...matrix.length)
				if (matrix[i] != next[i]) return true;
		return false;
	}

	public function apply(bitmap:BitmapData, width:Int, height:Int):Void
	{
		if (matrix == null || width <= 0 || height <= 0) return;
		final source = FlightCairoFilterPixels.read(bitmap);
		final pixels = Bytes.alloc(source.length);
		pixels.blit(0, source, 0, source.length);
		final stride = bitmap.width * 4;
		final edgeAlpha = edgeColor & 255;
		final edgeScale = edgeAlpha / 255;
		final fill = (Math.round((edgeColor >>> 24) * edgeScale) << 24)
			| (Math.round((edgeColor >>> 16 & 255) * edgeScale) << 16)
			| (Math.round((edgeColor >>> 8 & 255) * edgeScale) << 8) | edgeAlpha;
		final centerX = (matrixX - 1) >> 1;
		final centerY = (matrixY - 1) >> 1;
		for (y in 0...height)
		{
			for (x in 0...width)
			{
				var red = 0.0;
				var green = 0.0;
				var blue = 0.0;
				var alpha = 0.0;
				for (ky in 0...matrixY)
				{
					final sy = y + ky - centerY;
					for (kx in 0...matrixX)
					{
						final weight = matrix[ky * matrixX + kx];
						if (weight == 0) continue;
						final sx = x + kx - centerX;
						var color = fill;
						if (clamp || (sx >= 0 && sy >= 0 && sx < width && sy < height))
						{
							final row = Std.int(Math.max(0, Math.min(height - 1, sy)));
							final column = Std.int(Math.max(0, Math.min(width - 1, sx)));
							final offset = row * stride + column * 4;
							color = (source.get(offset) << 24) | (source.get(offset + 1) << 16) | (source.get(offset + 2) << 8) | source.get(offset + 3);
						}
						red += (color >>> 24) * weight;
						green += (color >>> 16 & 255) * weight;
						blue += (color >>> 8 & 255) * weight;
						alpha += (color & 255) * weight;
					}
				}
				final dst = y * stride + x * 4;
				// With preserveAlpha Flash leaves alpha out of the convolution; premultiplied color stays within it.
				final coverage = preserveAlpha ? source.get(dst + 3) : channel(alpha);
				pixels.set(dst, Math.round(Math.min(coverage, channel(red))));
				pixels.set(dst + 1, Math.round(Math.min(coverage, channel(green))));
				pixels.set(dst + 2, Math.round(Math.min(coverage, channel(blue))));
				pixels.set(dst + 3, Math.round(coverage));
			}
		}
		FlightCairoFilterPixels.write(bitmap, pixels);
	}

	/** Flash's row-major kernel, with absent entries as zero; null when the filter has no kernel. **/
	public static function kernel(values:Array<Float>, matrixX:Int, matrixY:Int):Array<Float>
	{
		if (values == null || matrixX <= 0 || matrixY <= 0) return null;
		return [for (i in 0...matrixX * matrixY) i < values.length ? finite(values[i]) : 0];
	}

	public static inline function size(value:Int):Int return value < 0 ? 0 : value > MAX_SIZE ? MAX_SIZE : value;

	private inline function channel(value:Float):Float return Math.max(0, Math.min(255, value / divisor + bias));
	private static inline function finite(value:Float):Float return Math.isFinite(value) ? value : 0;
	private static inline function normalizedDivisor(value:Float):Float return Math.isFinite(value) && value != 0 ? value : 1;
}
#end
