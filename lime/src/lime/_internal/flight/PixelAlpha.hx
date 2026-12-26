package lime._internal.flight;

/** Fixed-point multiplier used by Lime image operations and BitmapData. **/
@:noCompletion
class PixelAlpha
{
	public static inline function multiplier16(alpha:Int):Int
	{
		return Math.ceil(alpha * (65536 / 255));
	}
}
