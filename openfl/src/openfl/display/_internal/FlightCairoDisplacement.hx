package openfl.display._internal;

#if (openfl_flight_native_host && openfl_flight_desktop_bitmap_version && (hl || cpp))
import haxe.io.Bytes;
import openfl.display.BitmapData;
import openfl.filters.DisplacementMapFilter;
import openfl.geom.Matrix;

/** Applies Flight's nearest-pixel displacement to a Cairo cache. **/
@:noCompletion
@:access(openfl.display.BitmapData)
@:access(openfl.display._internal.FlightCairoBitmapDraw)
class FlightCairoDisplacement
{
	public static inline function finite(value:Float):Float return Math.isFinite(value) ? value : 0;

	public static function apply(bitmap:BitmapData, filter:DisplacementMapFilter, basis:Matrix, left:Int, top:Int,
			ratio:Float, width:Int, height:Int):Void
	{
		final map = filter.mapBitmap;
		if (map == null || !map.readable || map.__bitmap == null || map.width <= 0 || map.height <= 0 || width <= 0 || height <= 0) return;

		final componentX = filter.componentX;
		final componentY = filter.componentY;
		final scaleX = finite(filter.scaleX) / 256;
		final scaleY = finite(filter.scaleY) / 256;
		if (scaleX == 0 && scaleY == 0) return;
		final mapX = finite(filter.mapPoint?.x ?? 0);
		final mapY = finite(filter.mapPoint?.y ?? 0);
		final rasterToMap = new Matrix(1 / ratio, 0, 0, 1 / ratio, left, top);
		final inverseBasis = basis.clone();
		inverseBasis.invert();
		rasterToMap.concat(inverseBasis);
		rasterToMap.translate(-mapX, -mapY);

		final mode = filter.mode;
		final fill = Bytes.alloc(4);
		final alpha = Math.max(0, Math.min(1, finite(filter.alpha)));
		fill.set(0, Math.round(((filter.color >>> 16) & 255) * alpha));
		fill.set(1, Math.round(((filter.color >>> 8) & 255) * alpha));
		fill.set(2, Math.round((filter.color & 255) * alpha));
		fill.set(3, Math.round(alpha * 255));

		final source = FlightCairoBitmapDraw.readPixels(bitmap);
		final pixels = Bytes.alloc(source.length);
		pixels.blit(0, source, 0, source.length);
		final premultiplied = BitmapStorage.isPremultiplied(map.__bitmap);
		for (y in 0...height)
		{
			for (x in 0...width)
			{
				final cx = x + 0.5;
				final cy = y + 0.5;
				final mx = rasterToMap.a * cx + rasterToMap.c * cy + rasterToMap.tx;
				final my = rasterToMap.b * cx + rasterToMap.d * cy + rasterToMap.ty;
				var dx = 0.0;
				var dy = 0.0;
				if (mx >= 0 && my >= 0 && mx < map.width && my < map.height)
				{
					final rgba = BitmapStorage.read(map.__bitmap, Std.int(mx), Std.int(my));
					final color = (rgba & 255) == 0 ? 0 : BitmapData.__flightToArgb(rgba, premultiplied);
					final channelX = BitmapData.__bitmapChannel(color, componentX);
					final channelY = BitmapData.__bitmapChannel(color, componentY);
					if (channelX >= 0) dx = (channelX - 128) * scaleX;
					if (channelY >= 0) dy = (channelY - 128) * scaleY;
				}
				var sx = Math.ffloor(cx + finite(ratio * (basis.a * dx + basis.c * dy)));
				var sy = Math.ffloor(cy + finite(ratio * (basis.b * dx + basis.d * dy)));
				final output = (y * bitmap.width + x) * 4;
				if (sx < 0 || sy < 0 || sx >= width || sy >= height)
				{
					switch (mode)
					{
						case CLAMP:
							sx = Math.max(0, Math.min(width - 1, sx));
							sy = Math.max(0, Math.min(height - 1, sy));
						case COLOR:
							pixels.blit(output, fill, 0, 4);
							continue;
						case IGNORE:
							sx = x;
							sy = y;
						default:
							sx = (sx % width + width) % width;
							sy = (sy % height + height) % height;
					}
				}
				pixels.blit(output, source, (Std.int(sy) * bitmap.width + Std.int(sx)) * 4, 4);
			}
		}
		FlightCairoBitmapDraw.writePixels(bitmap, pixels);
	}
}
#end
