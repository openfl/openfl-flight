package openfl.display._internal;

#if (openfl_flight_native_host && (hl || cpp))
import haxe.io.Bytes;
import openfl.display.BitmapData;
import openfl.filters.BitmapFilter;
import openfl.filters.DropShadowFilter;
import openfl.filters.GlowFilter;

/** Composites the inner, knockout and hidden-source glow and shadow modes. **/
@:noCompletion
@:access(openfl.display._internal.FlightCairoBitmapDraw)
class FlightCairoGlowShadow
{
	private final color:Int;
	private final alpha:Float;
	private final strength:Float;
	private final quality:Int;
	private final blurX:Float;
	private final blurY:Float;
	private final angle:Float;
	private final distance:Float;
	private final inner:Bool;
	private final knockout:Bool;
	private final hide:Bool;

	private function new(color:Int, alpha:Float, strength:Float, quality:Int, blurX:Float, blurY:Float,
			inner:Bool, knockout:Bool, hide:Bool, angle:Float, distance:Float)
	{
		this.color = color;
		this.alpha = finite(alpha);
		this.strength = finite(strength);
		this.quality = quality;
		this.blurX = finite(blurX);
		this.blurY = finite(blurY);
		this.angle = finite(angle);
		this.distance = finite(distance);
		this.inner = inner;
		this.knockout = knockout;
		this.hide = hide;
	}

	public static function fromFilter(filter:BitmapFilter):FlightCairoGlowShadow
	{
		final glow = Std.downcast(filter, GlowFilter);
		if (glow != null) return new FlightCairoGlowShadow(glow.color, glow.alpha, glow.strength, glow.quality,
			glow.blurX, glow.blurY, glow.inner, glow.knockout, false, 0, 0);
		final shadow = Std.downcast(filter, DropShadowFilter);
		if (shadow != null) return new FlightCairoGlowShadow(shadow.color, shadow.alpha, shadow.strength, shadow.quality,
			shadow.blurX, shadow.blurY, shadow.inner, shadow.knockout, shadow.hideObject, shadow.angle, shadow.distance);
		return null;
	}

	public function hasChanged(filter:BitmapFilter):Bool
	{
		final glow = Std.downcast(filter, GlowFilter);
		if (glow != null) return settingsChanged(glow.color, glow.alpha, glow.strength, glow.quality, glow.blurX, glow.blurY, glow.inner, glow.knockout);
		final shadow:DropShadowFilter = cast filter;
		return settingsChanged(shadow.color, shadow.alpha, shadow.strength, shadow.quality, shadow.blurX, shadow.blurY, shadow.inner, shadow.knockout)
			|| angle != finite(shadow.angle) || distance != finite(shadow.distance) || hide != shadow.hideObject;
	}

	private inline function settingsChanged(color:Int, alpha:Float, strength:Float, quality:Int, blurX:Float, blurY:Float,
			inner:Bool, knockout:Bool):Bool
		return this.color != color || this.alpha != finite(alpha) || this.strength != finite(strength) || this.quality != quality
			|| this.blurX != finite(blurX) || this.blurY != finite(blurY) || this.inner != inner || this.knockout != knockout;

	public function apply(bitmap:BitmapData, prepareOriginal:BitmapData->Void):Bool
	{
		if (!inner && !knockout && !hide) return false;

		final source = FlightCairoBitmapDraw.readPixels(bitmap);
		final width = bitmap.width;
		final height = bitmap.height;
		final mask = new Array<Int>();
		final tint = Math.max(0, Math.min(1, alpha)) * (inner ? strength : Math.min(1, strength));
		for (index in 0...width * height)
		{
			final coverage = source.get(index * 4 + 3);
			mask.push(byte((inner ? 255 - coverage : coverage) * tint));
		}
		if (blurX > 0 || blurY > 0) BitmapFilterBlur.apply(mask, width, height, blurX, blurY, quality);
		final drawSource = inner && !hide && !knockout;
		if (drawSource && prepareOriginal != null) prepareOriginal(bitmap);
		final artwork = drawSource && prepareOriginal != null ? FlightCairoBitmapDraw.readPixels(bitmap) : source;
		final result = Bytes.alloc(source.length);
		final radians = angle * (Math.PI / 180);
		final x = Math.max(-width, Math.min(width, -Math.cos(radians) * distance));
		final y = Math.max(-height, Math.min(height, -Math.sin(radians) * distance));
		final left = Math.floor(x);
		final top = Math.floor(y);
		final fractionX = x - left;
		final fractionY = y - top;
		final repeat = Math.max(1, Math.ffloor(strength));
		final red = color >>> 16 & 255;
		final green = color >>> 8 & 255;
		final blue = color & 255;
		for (row in 0...height)
		{
			for (column in 0...width)
			{
				final offset = (row * width + column) * 4;
				var effect = sample(mask, width, height, column + left, row + top, fractionX, fractionY);
				final coverage = source.get(offset + 3);
				if (inner) effect *= coverage / 255;
				else
				{
					if (repeat > 1) effect = 255 * (1 - Math.pow(1 - effect / 255, repeat));
					if (knockout && !hide) effect *= (255 - coverage) / 255;
				}
				final opacity = byte(effect);
				final remainder = drawSource ? (255 - opacity) / 255 : 0;
				result.set(offset, composite(red, opacity, artwork.get(offset), remainder));
				result.set(offset + 1, composite(green, opacity, artwork.get(offset + 1), remainder));
				result.set(offset + 2, composite(blue, opacity, artwork.get(offset + 2), remainder));
				result.set(offset + 3, byte(opacity + artwork.get(offset + 3) * remainder));
			}
		}
		FlightCairoBitmapDraw.writePixels(bitmap, result);
		return true;
	}

	private static function sample(mask:Array<Int>, width:Int, height:Int, x:Int, y:Int, fx:Float, fy:Float):Float
	{
		final first = read(mask, width, height, x, y);
		if (fx == 0 && fy == 0) return first;
		final top = first * (1 - fx) + read(mask, width, height, x + 1, y) * fx;
		final bottom = read(mask, width, height, x, y + 1) * (1 - fx) + read(mask, width, height, x + 1, y + 1) * fx;
		return top * (1 - fy) + bottom * fy;
	}

	private static inline function read(mask:Array<Int>, width:Int, height:Int, x:Int, y:Int):Int
		return x < 0 || x >= width || y < 0 || y >= height ? 0 : mask[y * width + x] & 255;

	private static inline function composite(color:Int, opacity:Int, source:Int, remainder:Float):Int
		return byte(color * opacity / 255 + source * remainder);

	private static inline function byte(value:Float):Int return Math.round(Math.max(0, Math.min(255, value)));
	private static inline function finite(value:Float):Float return Math.isFinite(value) ? value : 0;
}
#end
