package lime.media.openal._internal;

#if openfl_flight_desktop_audio_samples
import lime.math.Vector4;

/** First-order FuMa B-format decode into the shared stereo output. **/
@:noCompletion
class BFormatStereo
{
	private static inline final W = 0.707106769;
	private static inline final X = 0.095662147;
	private static inline final Y = 0.499999970;
	public static final DEFAULT_GAINS = [W, W, X, X, Y, -Y, 0, 0];

	public final gains = DEFAULT_GAINS.copy();
	private final sourceForward = new Vector4();
	private final sourceUp = new Vector4();
	private final sourceLeft = new Vector4();
	private final listenerForward = new Vector4();
	private final listenerUp = new Vector4();
	private final listenerLeft = new Vector4();

	public function new() {}

	public function orient(forward:Vector4, up:Vector4, listener:Listener, relative:Bool):Bool
	{
		normalizeCopy(forward, sourceForward);
		normalizeCopy(up, sourceUp);
		sourceUp.crossProduct(sourceForward, sourceLeft).normalize();
		if (relative)
		{
			listenerForward.setTo(0, 0, -1);
			listenerLeft.setTo(-1, 0, 0);
		}
		else
		{
			normalizeCopy(listener.forward, listenerForward);
			normalizeCopy(listener.up, listenerUp);
			listenerUp.crossProduct(listenerForward, listenerLeft).normalize();
		}
		final forwardChanged = setAxis(2, sourceForward);
		final leftChanged = setAxis(4, sourceLeft);
		final upChanged = setAxis(6, sourceUp);
		return forwardChanged || leftChanged || upChanged;
	}

	private function setAxis(index:Int, axis:Vector4):Bool
	{
		final front = X * axis.dotProduct(listenerForward);
		final side = Y * axis.dotProduct(listenerLeft);
		final left = front + side;
		final right = front - side;
		if (gains[index] == left && gains[index + 1] == right) return false;
		gains[index] = left;
		gains[index + 1] = right;
		return true;
	}

	private static function normalizeCopy(from:Vector4, to:Vector4):Void
	{
		final maximum = Math.max(Math.abs(from.x), Math.max(Math.abs(from.y), Math.abs(from.z)));
		if (maximum == 0) to.setTo(0, 0, 0);
		else
		{
			to.setTo(from.x / maximum, from.y / maximum, from.z / maximum);
			to.normalize();
		}
	}
}
#end
