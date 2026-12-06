package lime.media.openal._internal;

#if openfl_flight_desktop_audio_samples
import lime.math.Vector4;
import lime.media.openal._internal.SourceObjects.PCMBuffer;

@:noCompletion
enum abstract BFormatLayout(Int) from Int to Int
{
	var FuMa = 0;
	var ACN = 1;
}

@:noCompletion
enum abstract BFormatScaling(Int) from Int to Int
{
	var FuMa = 0;
	var SN3D = 1;
	var N3D = 2;
}

/** First-order B-format decode into the shared stereo output. **/
@:noCompletion
class BFormatStereo
{
	private static inline final FUMA_W = 0.707106769;
	private static inline final X = 0.095662147;
	private static inline final Y = 0.499999970;
	private static inline final N3D_DIRECTIONAL = 0.5773502691896258;

	public final gains = [FUMA_W, FUMA_W, X, X, Y, -Y, 0, 0];
	private final sourceForward = new Vector4();
	private final sourceUp = new Vector4();
	private final sourceLeft = new Vector4();
	private final listenerForward = new Vector4();
	private final listenerUp = new Vector4();
	private final listenerLeft = new Vector4();

	public function new() {}

	public function orient(forward:Vector4, up:Vector4, listener:Listener, relative:Bool, buffer:PCMBuffer):Bool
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
		final isACN = buffer.ambisonicLayout == BFormatLayout.ACN;
		final is3D = buffer.channelLayout == PCMChannels.BFormat3D;
		final directionScale = buffer.ambisonicScaling == BFormatScaling.N3D ? N3D_DIRECTIONAL : 1;
		final omni = buffer.ambisonicScaling == BFormatScaling.FuMa ? FUMA_W : 0.5;
		final omniChanged = setGains(0, omni, omni);
		// FuMa uses WXY or WXYZ. ACN uses WYX or WYZX.
		final forwardChanged = setAxis(isACN ? (is3D ? 6 : 4) : 2, sourceForward, directionScale);
		final leftChanged = setAxis(isACN ? 2 : 4, sourceLeft, directionScale);
		final upChanged = is3D && setAxis(isACN ? 4 : 6, sourceUp, directionScale);
		return omniChanged || forwardChanged || leftChanged || upChanged;
	}

	private function setAxis(index:Int, axis:Vector4, scale:Float):Bool
	{
		final front = X * axis.dotProduct(listenerForward);
		final side = Y * axis.dotProduct(listenerLeft);
		return setGains(index, (front + side) * scale, (front - side) * scale);
	}

	private function setGains(index:Int, left:Float, right:Float):Bool
	{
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
