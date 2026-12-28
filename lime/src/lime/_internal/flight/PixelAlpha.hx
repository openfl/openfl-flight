package lime._internal.flight;

/** Fixed-point multiplier used by Lime image operations and BitmapData. **/
@:noCompletion
class PixelAlpha
{
	public static inline function multiplier16(alpha:Int):Int
	{
		return Math.ceil(alpha * (65536 / 255));
	}

	/** A channel premultiplied by `alpha`, rounded to the nearest, as Lime 8.4.0's RGBA and native image code give it **/
	public static inline function multiply(channel:Int, alpha:Int):Int
	{
		return Std.int((channel * alpha + 127) / 255);
	}

	/** A premultiplied channel unmultiplied by `alpha` (not 0), rounded to the nearest and at most 0xFF, as Lime 8.4.0 gives it **/
	public static inline function unmultiply(channel:Int, alpha:Int):Int
	{
		final value = Std.int((channel * 255 + (alpha >> 1)) / alpha);
		return value > 0xFF ? 0xFF : value;
	}
}
