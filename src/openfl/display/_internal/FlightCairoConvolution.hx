package openfl.display._internal;

#if (openfl_flight_native_host && (hl || cpp))
import haxe.io.Bytes;
import openfl.display.BitmapData;
import openfl.filters.BitmapFilter;
import openfl.filters.ConvolutionFilter;

/** Snapshots and applies the display filter's 3×3 kernel to a Cairo cache. **/
@:noCompletion
@:access(openfl.display._internal.FlightCairoBitmapDraw)
class FlightCairoConvolution
{
	private final matrix:Array<Float>;
	private final divisor:Float;
	private final bias:Float;
	private final preserveAlpha:Bool;
	private final clamp:Bool;
	private final edgeColor:Int;

	public function new(filter:ConvolutionFilter)
	{
		final kernel = filter.matrix;
		matrix = hasKernel(kernel) ? [for (i in 0...9) finite(kernel[i])] : null;
		divisor = normalizedDivisor(filter.divisor);
		bias = finite(filter.bias) * 255;
		preserveAlpha = filter.preserveAlpha;
		clamp = filter.clamp;
		edgeColor = Std.int(BitmapFilter.__flightColor(filter.color, finite(filter.alpha)));
	}

	public function hasChanged(filter:ConvolutionFilter):Bool
	{
		final kernel = filter.matrix;
		if (!hasKernel(kernel)) return matrix != null;
		if (matrix == null || divisor != normalizedDivisor(filter.divisor) || bias != finite(filter.bias) * 255
			|| preserveAlpha != filter.preserveAlpha || clamp != filter.clamp
			|| edgeColor != Std.int(BitmapFilter.__flightColor(filter.color, finite(filter.alpha)))) return true;
		for (i in 0...9)
			if (matrix[i] != finite(kernel[i])) return true;
		return false;
	}

	public function apply(bitmap:BitmapData, width:Int, height:Int):Void
	{
		if (matrix == null || width <= 0 || height <= 0) return;
		final source = FlightCairoBitmapDraw.readPixels(bitmap);
		final pixels = Bytes.alloc(source.length);
		pixels.blit(0, source, 0, source.length);
		final stride = bitmap.width * 4;
		final edgeAlpha = edgeColor & 255;
		final edgeScale = edgeAlpha / 255;
		final fill = (Math.round((edgeColor >>> 24) * edgeScale) << 24)
			| (Math.round((edgeColor >>> 16 & 255) * edgeScale) << 16)
			| (Math.round((edgeColor >>> 8 & 255) * edgeScale) << 8) | edgeAlpha;
		for (y in 0...height)
		{
			for (x in 0...width)
			{
				var red = 0.0;
				var green = 0.0;
				var blue = 0.0;
				var alpha = 0.0;
				for (ky in 0...3)
				{
					// Flight's effect UVs start at the bottom of the render target.
					final sy = y + 1 - ky;
					for (kx in 0...3)
					{
						final weight = matrix[ky * 3 + kx];
						if (weight == 0) continue;
						final sx = x + kx - 1;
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
				final convolvedAlpha = channel(alpha);
				final coverage = preserveAlpha ? source.get(dst + 3) : convolvedAlpha;
				// Match Flight's WGPU preserve-alpha pass and keep Cairo pixels premultiplied.
				final factor = preserveAlpha ? (convolvedAlpha > 0 ? coverage / convolvedAlpha : 0) : 1;
				pixels.set(dst, Math.round(Math.min(coverage, channel(red) * factor)));
				pixels.set(dst + 1, Math.round(Math.min(coverage, channel(green) * factor)));
				pixels.set(dst + 2, Math.round(Math.min(coverage, channel(blue) * factor)));
				pixels.set(dst + 3, Math.round(coverage));
			}
		}
		FlightCairoBitmapDraw.writePixels(bitmap, pixels);
	}

	private inline function channel(value:Float):Float return Math.max(0, Math.min(255, value / divisor + bias));
	private static inline function finite(value:Float):Float return Math.isFinite(value) ? value : 0;
	private static inline function normalizedDivisor(value:Float):Float return Math.isFinite(value) && value > 0 ? value : 1;
	private static inline function hasKernel(matrix:Array<Float>):Bool return matrix != null && matrix.length >= 9;
}
#end
