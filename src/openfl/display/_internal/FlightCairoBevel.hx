package openfl.display._internal;

#if (openfl_flight_native_host && (hl || cpp))
import haxe.io.Bytes;
import openfl.display.BitmapData;
import openfl.filters.BevelFilter;
import openfl.geom.Point;

/** Applies Flight's bevel lighting to a Cairo cache's blurred alpha mask. **/
@:noCompletion
@:access(openfl.display._internal.FlightCairoBitmapDraw)
class FlightCairoBevel
{
	private final settings:BevelFilter;

	public function new(filter:BevelFilter)
	{
		settings = cast filter.clone();
	}

	public function hasChanged(filter:BevelFilter):Bool
	{
		return filter.type != settings.type || filter.knockout != settings.knockout || filter.quality != settings.quality
			|| filter.highlightColor != settings.highlightColor || filter.shadowColor != settings.shadowColor
			|| finite(filter.highlightAlpha) != finite(settings.highlightAlpha) || finite(filter.shadowAlpha) != finite(settings.shadowAlpha)
			|| finite(filter.angle) != finite(settings.angle) || finite(filter.distance) != finite(settings.distance)
			|| finite(filter.blurX) != finite(settings.blurX) || finite(filter.blurY) != finite(settings.blurY)
			|| finite(filter.strength) != finite(settings.strength);
	}

	public function apply(bitmap:BitmapData, prepareOriginal:BitmapData->Void):Void
	{
		final width = bitmap.width;
		final height = bitmap.height;
		final source = FlightCairoBitmapDraw.readPixels(bitmap);
		final mask = [for (i in 0...width * height) source.get(i * 4 + 3)];
		final blurX = finite(settings.blurX);
		final blurY = finite(settings.blurY);
		if (blurX > 0 || blurY > 0) BitmapFilterBlur.apply(mask, width, height, blurX, blurY, settings.quality);

		final drawSource = !settings.knockout;
		if (drawSource && prepareOriginal != null) prepareOriginal(bitmap);
		final artwork = drawSource && prepareOriginal != null ? FlightCairoBitmapDraw.readPixels(bitmap) : source;
		final result = Bytes.alloc(source.length);
		final light = lightOffset(settings);
		final dx = Std.int(Math.max(-width, Math.min(width, light.x)));
		final dy = Std.int(Math.max(-height, Math.min(height, light.y)));
		final inner = settings.type == "inner";
		final outer = settings.type == "outer";
		final highlightAlpha = finite(settings.highlightAlpha);
		final shadowAlpha = finite(settings.shadowAlpha);
		final strength = finite(settings.strength);
		for (y in 0...height)
		{
			for (x in 0...width)
			{
				final offset = (y * width + x) * 4;
				final towardLight = FlightCairoFilterPixels.alphaAt(mask, width, height, x - dx, y - dy);
				final awayFromLight = FlightCairoFilterPixels.alphaAt(mask, width, height, x + dx, y + dy);
				final gradient = towardLight - awayFromLight;
				final highlight = gradient >= 0;
				final coverage = source.get(offset + 3) / 255;
				final clip = inner ? coverage : (outer ? 1 - coverage : 1);
				final effectAlpha = highlight ? highlightAlpha : shadowAlpha;
				final opacity = Math.min(255, Math.abs(gradient) * strength) * effectAlpha * clip;
				final color = highlight ? settings.highlightColor : settings.shadowColor;
				final alpha = FlightCairoFilterPixels.byte(drawSource ? opacity : opacity * (1 - coverage));
				FlightCairoFilterPixels.writeOver(result, artwork, offset, color, alpha, drawSource);
			}
		}
		FlightCairoBitmapDraw.writePixels(bitmap, result);
	}

	public static function lightOffset(filter:BevelFilter):Point
	{
		final radians = finite(filter.angle) * (Math.PI / 180);
		final distance = finite(filter.distance);
		return new Point(Math.ffloor(Math.cos(radians) * distance + 0.5), Math.ffloor(Math.sin(radians) * distance + 0.5));
	}

	private static inline function finite(value:Float):Float return Math.isFinite(value) ? value : 0;
}
#end
