package lime.media.openal._internal;

#if openfl_flight_desktop_audio_samples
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

	public inline function stereoGains():Array<Float>
	{
		return switch (cast this : PCMChannels)
		{
			case Mono, Stereo: null;
			case Rear: REAR_GAINS;
			case Quad: QUAD_GAINS;
			case Surround51: SURROUND_51_GAINS;
			case Surround61: SURROUND_61_GAINS;
			case Surround71: SURROUND_71_GAINS;
			case BFormat2D, BFormat3D: BFormatStereo.DEFAULT_GAINS;
		}
	}
}
#end
