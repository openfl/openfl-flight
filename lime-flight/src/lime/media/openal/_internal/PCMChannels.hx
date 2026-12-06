package lime.media.openal._internal;

#if openfl_flight_desktop_audio_samples
@:noCompletion
enum abstract DirectChannelMode(Int) from Int to Int
{
	var Disabled = 0;
	var Drop = 1;
	var Remix = 2;
}

@:noCompletion
enum abstract PCMChannels(Int)
{
	var Mono;
	var Stereo;
	var Rear;
	var Quad;
	var Surround51;
	var Surround61;
	var Surround71;
	var BFormat2D;
	var BFormat3D;

	private static inline final CENTER = 0.59566212;
	private static inline final REAR_NEAR = 0.66715413;
	private static inline final REAR_FAR = 0.16715412;
	private static inline final REMIX_SIDE = 1 / 9;
	private static inline final REMIX_BACK_CENTER = 1 / 18;

	// Left and right coefficients for each input speaker in OpenAL channel order.
	private static final REAR_GAINS = [REAR_NEAR, REAR_FAR, REAR_FAR, REAR_NEAR];
	private static final QUAD_GAINS = [1.0, 0, 0, 1, 0.78591001, 0.07880330, 0.07880330, 0.78591001];
	private static final SURROUND_51_GAINS = [
		1.0, 0, 0, 1, CENTER, CENTER, 0, 0, 0.93712789, -0.00256465, -0.00256465, 0.93712789
	];
	private static final SURROUND_61_GAINS = [
		1.0, 0, 0, 1, CENTER, CENTER, 0, 0, 0.40433785, 0.40433785, 1, 0, 0, 1
	];
	private static final SURROUND_71_GAINS = [
		1.0, 0, 0, 1, CENTER, CENTER, 0, 0, REAR_NEAR, REAR_FAR, REAR_FAR, REAR_NEAR, 1, 0, 0, 1
	];
	private static final SILENT_REAR = [0.0, 0, 0, 0];
	private static final FRONT_ONLY = [1.0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
	private static final REMIX_REAR = [REMIX_SIDE, 0, 0, REMIX_SIDE];
	private static final REMIX_QUAD = [1.0, 0, 0, 1, REMIX_SIDE, 0, 0, REMIX_SIDE];
	private static final REMIX_51 = [1.0, 0, 0, 1, 0.5, 0.5, 0, 0, REMIX_SIDE, 0, 0, REMIX_SIDE];
	private static final REMIX_61 = [1.0, 0, 0, 1, 0.5, 0.5, 0, 0, REMIX_BACK_CENTER, REMIX_BACK_CENTER, REMIX_SIDE, 0, 0, REMIX_SIDE];
	private static final REMIX_71 = [1.0, 0, 0, 1, 0.5, 0.5, 0, 0, REMIX_SIDE, 0, 0, REMIX_SIDE, REMIX_SIDE, 0, 0, REMIX_SIDE];

	public inline function count():Int
	{
		return switch (cast this : PCMChannels)
		{
			case Mono: 1;
			case Stereo, Rear: 2;
			case BFormat2D: 3;
			case Quad, BFormat3D: 4;
			case Surround51: 6;
			case Surround61: 7;
			case Surround71: 8;
		}
	}

	public inline function isBFormat():Bool
	{
		final layout:PCMChannels = cast this;
		return layout == BFormat2D || layout == BFormat3D;
	}

	public function stereoGains(mode:DirectChannelMode):Array<Float>
	{
		if (mode != DirectChannelMode.Disabled)
		{
			return switch (cast this : PCMChannels)
			{
				case Mono, Stereo, BFormat2D, BFormat3D: null;
				case Rear: mode == DirectChannelMode.Drop ? SILENT_REAR : REMIX_REAR;
				case Quad: mode == DirectChannelMode.Drop ? FRONT_ONLY : REMIX_QUAD;
				case Surround51: mode == DirectChannelMode.Drop ? FRONT_ONLY : REMIX_51;
				case Surround61: mode == DirectChannelMode.Drop ? FRONT_ONLY : REMIX_61;
				case Surround71: mode == DirectChannelMode.Drop ? FRONT_ONLY : REMIX_71;
			}
		}
		return switch (cast this : PCMChannels)
		{
			case Mono, Stereo, BFormat2D, BFormat3D: null;
			case Rear: REAR_GAINS;
			case Quad: QUAD_GAINS;
			case Surround51: SURROUND_51_GAINS;
			case Surround61: SURROUND_61_GAINS;
			case Surround71: SURROUND_71_GAINS;
		}
	}

	public static function stereoAngleGains(left:Float, right:Float):Array<Float>
	{
		final gains = [0.0, 0, 0, 0];
		setAngleGains(gains, 0, left);
		setAngleGains(gains, 2, right);
		return gains;
	}

	private static function setAngleGains(gains:Array<Float>, index:Int, angle:Float):Void
	{
		// OpenAL spreads the front stereo arc to the side speakers.
		final sideAngle = Math.PI / 2;
		if (Math.abs(angle) <= sideAngle) angle = Math.max(-sideAngle, Math.min(sideAngle, 3 * angle));
		final front = 0.5 + (CENTER - 0.5) * Math.cos(angle);
		final side = 0.5 * Math.sin(angle);
		gains[index] = front + side;
		gains[index + 1] = front - side;
	}
}
#end
