package lime.media.openal;

#if (!lime_doc_gen || lime_openal)
import lime.math.Vector4;
import lime.system.CFFIPointer;
import lime.utils.ArrayBufferView;
#if openfl_flight_native_host
import haxe.io.FPHelper;
import lime.media.openal._internal.ADPCM;
import lime.media.openal._internal.BFormatStereo.BFormatLayout;
import lime.media.openal._internal.BFormatStereo.BFormatScaling;
import lime.media.openal._internal.PCMChannels;
import lime.media.openal._internal.PCMChannels.DirectChannelMode;
import lime.media.openal._internal.SourceObjects.PCMBuffer;
import lime.media.openal._internal.SourceObjects.PCMEncoding;
import lime.media.openal._internal.SourceObjects.Source;
#end
#if openfl_flight_native_host
import lime.media.openal._internal.Filter;
#end
#if openfl_flight_native_host
import lime._internal.flight.AudioDevice;
import lime.media.openal._internal.AuxiliaryEffects.AuxiliarySlot;
import lime.media.openal._internal.AuxiliaryEffects.Effect;
#end
#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(lime._internal.backend.native.NativeCFFI)
class AL
{
	public static inline var NONE:Int = 0;
	public static inline var FALSE:Int = 0;
	public static inline var TRUE:Int = 1;
	public static inline var SOURCE_RELATIVE:Int = 0x202;
	public static inline var CONE_INNER_ANGLE:Int = 0x1001;
	public static inline var CONE_OUTER_ANGLE:Int = 0x1002;
	public static inline var PITCH:Int = 0x1003;
	public static inline var POSITION:Int = 0x1004;
	public static inline var DIRECTION:Int = 0x1005;
	public static inline var VELOCITY:Int = 0x1006;
	public static inline var LOOPING:Int = 0x1007;
	public static inline var BUFFER:Int = 0x1009;
	public static inline var GAIN:Int = 0x100A;
	public static inline var MIN_GAIN:Int = 0x100D;
	public static inline var MAX_GAIN:Int = 0x100E;
	public static inline var ORIENTATION:Int = 0x100F;
	public static inline var SOURCE_STATE:Int = 0x1010;
	public static inline var INITIAL:Int = 0x1011;
	public static inline var PLAYING:Int = 0x1012;
	public static inline var PAUSED:Int = 0x1013;
	public static inline var STOPPED:Int = 0x1014;
	public static inline var BUFFERS_QUEUED:Int = 0x1015;
	public static inline var BUFFERS_PROCESSED:Int = 0x1016;
	public static inline var REFERENCE_DISTANCE:Int = 0x1020;
	public static inline var ROLLOFF_FACTOR:Int = 0x1021;
	public static inline var CONE_OUTER_GAIN:Int = 0x1022;
	public static inline var MAX_DISTANCE:Int = 0x1023;
	/**
		The name of a source's playback offset in sample frames, with the output's
		latency in nanoseconds, from the `AL_SOFT_source_latency` extension of
		OpenAL Soft. OpenAL Soft gives these only as 64-bit integers, which no Lime
		call reads, so `getSourcedvSOFT` gives 0 for it. Use
		`SEC_OFFSET_LATENCY_SOFT` instead.
	**/
	public static inline var SAMPLE_OFFSET_LATENCY_SOFT:Int = 0x1200;

	/**
		The name to read with `getSourcedvSOFT` for a source's playback offset and
		the output's latency, both in seconds, from the `AL_SOFT_source_latency`
		extension of OpenAL Soft.
	**/
	public static inline var SEC_OFFSET_LATENCY_SOFT:Int = 0x1201;

	public static inline var SEC_OFFSET:Int = 0x1024;
	public static inline var SAMPLE_OFFSET:Int = 0x1025;
	public static inline var BYTE_OFFSET:Int = 0x1026;
	public static inline var SOURCE_TYPE:Int = 0x1027;
	public static inline var STATIC:Int = 0x1028;
	public static inline var STREAMING:Int = 0x1029;
	public static inline var UNDETERMINED:Int = 0x1030;
	public static inline var FORMAT_MONO8:Int = 0x1100;
	public static inline var FORMAT_MONO16:Int = 0x1101;
	public static inline var FORMAT_STEREO8:Int = 0x1102;
	public static inline var FORMAT_STEREO16:Int = 0x1103;
	public static inline var FREQUENCY:Int = 0x2001;
	public static inline var BITS:Int = 0x2002;
	public static inline var CHANNELS:Int = 0x2003;
	public static inline var SIZE:Int = 0x2004;
	public static inline var NO_ERROR:Int = 0;
	public static inline var INVALID_NAME:Int = 0xA001;
	public static inline var INVALID_ENUM:Int = 0xA002;
	public static inline var INVALID_VALUE:Int = 0xA003;
	public static inline var INVALID_OPERATION:Int = 0xA004;
	public static inline var OUT_OF_MEMORY:Int = 0xA005;
	public static inline var VENDOR:Int = 0xB001;
	public static inline var VERSION:Int = 0xB002;
	public static inline var RENDERER:Int = 0xB003;
	public static inline var EXTENSIONS:Int = 0xB004;
	public static inline var DOPPLER_FACTOR:Int = 0xC000;
	public static inline var SPEED_OF_SOUND:Int = 0xC003;
	public static inline var DOPPLER_VELOCITY:Int = 0xC001;
	public static inline var DISTANCE_MODEL:Int = 0xD000;
	public static inline var INVERSE_DISTANCE:Int = 0xD001;
	public static inline var INVERSE_DISTANCE_CLAMPED:Int = 0xD002;
	public static inline var LINEAR_DISTANCE:Int = 0xD003;
	public static inline var LINEAR_DISTANCE_CLAMPED:Int = 0xD004;
	public static inline var EXPONENT_DISTANCE:Int = 0xD005;
	public static inline var EXPONENT_DISTANCE_CLAMPED:Int = 0xD006;
	public static inline var METERS_PER_UNIT:Int = 0x20004;
	/* Source properties. */
	public static inline var DIRECT_FILTER:Int = 0x20005;
	public static inline var AUXILIARY_SEND_FILTER:Int = 0x20006;
	public static inline var AIR_ABSORPTION_FACTOR:Int = 0x20007;
	public static inline var ROOM_ROLLOFF_FACTOR:Int = 0x20008;
	public static inline var CONE_OUTER_GAINHF:Int = 0x20009;
	public static inline var DIRECT_FILTER_GAINHF_AUTO:Int = 0x2000A;
	public static inline var AUXILIARY_SEND_FILTER_GAIN_AUTO:Int = 0x2000B;
	public static inline var AUXILIARY_SEND_FILTER_GAINHF_AUTO:Int = 0x2000C;
	/* Effect properties. */
	/* Reverb effect parameters */
	public static inline var REVERB_DENSITY:Int = 0x0001;
	public static inline var REVERB_DIFFUSION:Int = 0x0002;
	public static inline var REVERB_GAIN:Int = 0x0003;
	public static inline var REVERB_GAINHF:Int = 0x0004;
	public static inline var REVERB_DECAY_TIME:Int = 0x0005;
	public static inline var REVERB_DECAY_HFRATIO:Int = 0x0006;
	public static inline var REVERB_REFLECTIONS_GAIN:Int = 0x0007;
	public static inline var REVERB_REFLECTIONS_DELAY:Int = 0x0008;
	public static inline var REVERB_LATE_REVERB_GAIN:Int = 0x0009;
	public static inline var REVERB_LATE_REVERB_DELAY:Int = 0x000A;
	public static inline var REVERB_AIR_ABSORPTION_GAINHF:Int = 0x000B;
	public static inline var REVERB_ROOM_ROLLOFF_FACTOR:Int = 0x000C;
	public static inline var REVERB_DECAY_HFLIMIT:Int = 0x000D;
	/* EAX Reverb effect parameters */ // Windows only... ?
	public static inline var EAXREVERB_DENSITY:Int = 0x0001;
	public static inline var EAXREVERB_DIFFUSION:Int = 0x0002;
	public static inline var EAXREVERB_GAIN:Int = 0x0003;
	public static inline var EAXREVERB_GAINHF:Int = 0x0004;
	public static inline var EAXREVERB_GAINLF:Int = 0x0005;
	public static inline var EAXREVERB_DECAY_TIME:Int = 0x0006;
	public static inline var EAXREVERB_DECAY_HFRATIO:Int = 0x0007;
	public static inline var EAXREVERB_DECAY_LFRATIO:Int = 0x0008;
	public static inline var EAXREVERB_REFLECTIONS_GAIN:Int = 0x0009;
	public static inline var EAXREVERB_REFLECTIONS_DELAY:Int = 0x000A;
	public static inline var EAXREVERB_REFLECTIONS_PAN:Int = 0x000B;
	public static inline var EAXREVERB_LATE_REVERB_GAIN:Int = 0x000C;
	public static inline var EAXREVERB_LATE_REVERB_DELAY:Int = 0x000D;
	public static inline var EAXREVERB_LATE_REVERB_PAN:Int = 0x000E;
	public static inline var EAXREVERB_ECHO_TIME:Int = 0x000F;
	public static inline var EAXREVERB_ECHO_DEPTH:Int = 0x0010;
	public static inline var EAXREVERB_MODULATION_TIME:Int = 0x0011;
	public static inline var EAXREVERB_MODULATION_DEPTH:Int = 0x0012;
	public static inline var EAXREVERB_AIR_ABSORPTION_GAINHF:Int = 0x0013;
	public static inline var EAXREVERB_HFREFERENCE:Int = 0x0014;
	public static inline var EAXREVERB_LFREFERENCE:Int = 0x0015;
	public static inline var EAXREVERB_ROOM_ROLLOFF_FACTOR:Int = 0x0016;
	public static inline var EAXREVERB_DECAY_HFLIMIT:Int = 0x0017;
	/* Chorus effect parameters */
	public static inline var CHORUS_WAVEFORM:Int = 0x0001;
	public static inline var CHORUS_PHASE:Int = 0x0002;
	public static inline var CHORUS_RATE:Int = 0x0003;
	public static inline var CHORUS_DEPTH:Int = 0x0004;
	public static inline var CHORUS_FEEDBACK:Int = 0x0005;
	public static inline var CHORUS_DELAY:Int = 0x0006;
	/* Distortion effect parameters */
	public static inline var DISTORTION_EDGE:Int = 0x0001;
	public static inline var DISTORTION_GAIN:Int = 0x0002;
	public static inline var DISTORTION_LOWPASS_CUTOFF:Int = 0x0003;
	public static inline var DISTORTION_EQCENTER:Int = 0x0004;
	public static inline var DISTORTION_EQBANDWIDTH:Int = 0x0005;
	/* Echo effect parameters */
	public static inline var ECHO_DELAY:Int = 0x0001;
	public static inline var ECHO_LRDELAY:Int = 0x0002;
	public static inline var ECHO_DAMPING:Int = 0x0003;
	public static inline var ECHO_FEEDBACK:Int = 0x0004;
	public static inline var ECHO_SPREAD:Int = 0x0005;
	/* Flanger effect parameters */
	public static inline var FLANGER_WAVEFORM:Int = 0x0001;
	public static inline var FLANGER_PHASE:Int = 0x0002;
	public static inline var FLANGER_RATE:Int = 0x0003;
	public static inline var FLANGER_DEPTH:Int = 0x0004;
	public static inline var FLANGER_FEEDBACK:Int = 0x0005;
	public static inline var FLANGER_DELAY:Int = 0x0006;
	/* Frequency shifter effect parameters */
	public static inline var FREQUENCY_SHIFTER_FREQUENCY:Int = 0x0001;
	public static inline var FREQUENCY_SHIFTER_LEFT_DIRECTION:Int = 0x0002;
	public static inline var FREQUENCY_SHIFTER_RIGHT_DIRECTION:Int = 0x0003;
	/* Vocal morpher effect parameters */
	public static inline var VOCAL_MORPHER_PHONEMEA:Int = 0x0001;
	public static inline var VOCAL_MORPHER_PHONEMEA_COARSE_TUNING:Int = 0x0002;
	public static inline var VOCAL_MORPHER_PHONEMEB:Int = 0x0003;
	public static inline var VOCAL_MORPHER_PHONEMEB_COARSE_TUNING:Int = 0x0004;
	public static inline var VOCAL_MORPHER_WAVEFORM:Int = 0x0005;
	public static inline var VOCAL_MORPHER_RATE:Int = 0x0006;
	/* Pitchshifter effect parameters */
	public static inline var PITCH_SHIFTER_COARSE_TUNE:Int = 0x0001;
	public static inline var PITCH_SHIFTER_FINE_TUNE:Int = 0x0002;
	/* Ringmodulator effect parameters */
	public static inline var RING_MODULATOR_FREQUENCY:Int = 0x0001;
	public static inline var RING_MODULATOR_HIGHPASS_CUTOFF:Int = 0x0002;
	public static inline var RING_MODULATOR_WAVEFORM:Int = 0x0003;
	/* Autowah effect parameters */
	public static inline var AUTOWAH_ATTACK_TIME:Int = 0x0001;
	public static inline var AUTOWAH_RELEASE_TIME:Int = 0x0002;
	public static inline var AUTOWAH_RESONANCE:Int = 0x0003;
	public static inline var AUTOWAH_PEAK_GAIN:Int = 0x0004;
	/* Compressor effect parameters */
	public static inline var COMPRESSOR_ONOFF:Int = 0x0001;
	/* Equalizer effect parameters */
	public static inline var EQUALIZER_LOW_GAIN:Int = 0x0001;
	public static inline var EQUALIZER_LOW_CUTOFF:Int = 0x0002;
	public static inline var EQUALIZER_MID1_GAIN:Int = 0x0003;
	public static inline var EQUALIZER_MID1_CENTER:Int = 0x0004;
	public static inline var EQUALIZER_MID1_WIDTH:Int = 0x0005;
	public static inline var EQUALIZER_MID2_GAIN:Int = 0x0006;
	public static inline var EQUALIZER_MID2_CENTER:Int = 0x0007;
	public static inline var EQUALIZER_MID2_WIDTH:Int = 0x0008;
	public static inline var EQUALIZER_HIGH_GAIN:Int = 0x0009;
	public static inline var EQUALIZER_HIGH_CUTOFF:Int = 0x000A;
	/* Effect type */
	public static inline var EFFECT_FIRST_PARAMETER:Int = 0x0000;
	public static inline var EFFECT_LAST_PARAMETER:Int = 0x8000;
	public static inline var EFFECT_TYPE:Int = 0x8001;
	/* Effect types, used with the AL_EFFECT_TYPE property */
	public static inline var EFFECT_NULL:Int = 0x0000;
	public static inline var EFFECT_EAXREVERB:Int = 0x8000;
	public static inline var EFFECT_REVERB:Int = 0x0001;
	public static inline var EFFECT_CHORUS:Int = 0x0002;
	public static inline var EFFECT_DISTORTION:Int = 0x0003;
	public static inline var EFFECT_ECHO:Int = 0x0004;
	public static inline var EFFECT_FLANGER:Int = 0x0005;
	public static inline var EFFECT_FREQUENCY_SHIFTER:Int = 0x0006;
	public static inline var EFFECT_VOCAL_MORPHER:Int = 0x0007;
	public static inline var EFFECT_PITCH_SHIFTER:Int = 0x0008;
	public static inline var EFFECT_RING_MODULATOR:Int = 0x0009;
	public static inline var FFECT_AUTOWAH:Int = 0x000A;
	public static inline var EFFECT_AUTOWAH:Int = 0x000A;
	public static inline var EFFECT_COMPRESSOR:Int = 0x000B;
	public static inline var EFFECT_EQUALIZER:Int = 0x000C;
	/* Auxiliary Effect Slot properties. */
	public static inline var EFFECTSLOT_EFFECT:Int = 0x0001;
	public static inline var EFFECTSLOT_GAIN:Int = 0x0002;
	public static inline var EFFECTSLOT_AUXILIARY_SEND_AUTO:Int = 0x0003;
	/* NULL Auxiliary Slot ID to disable a source send. */
	/* Filter properties. */
	/* Lowpass filter parameters */
	public static inline var LOWPASS_GAIN:Int = 0x0001;
	public static inline var LOWPASS_GAINHF:Int = 0x0002;
	/* Highpass filter parameters */
	public static inline var HIGHPASS_GAIN:Int = 0x0001;
	public static inline var HIGHPASS_GAINLF:Int = 0x0002;
	/* Bandpass filter parameters */
	public static inline var BANDPASS_GAIN:Int = 0x0001;
	public static inline var BANDPASS_GAINLF:Int = 0x0002;
	public static inline var BANDPASS_GAINHF:Int = 0x0003;
	/* Filter type */
	public static inline var FILTER_FIRST_PARAMETER:Int = 0x0000;
	public static inline var FILTER_LAST_PARAMETER:Int = 0x8000;
	public static inline var FILTER_TYPE:Int = 0x8001;
	/* Filter types, used with the AL_FILTER_TYPE property */
	public static inline var FILTER_NULL:Int = 0x0000;
	public static inline var FILTER_LOWPASS:Int = 0x0001;
	public static inline var FILTER_HIGHPASS:Int = 0x0002;
	public static inline var FILTER_BANDPASS:Int = 0x0003;
	#if lime_openalsoft
	/* AL_SOFT_direct_channels extension */
	public static inline var DIRECT_CHANNELS_SOFT:Int = 0x1033;
	/* AL_SOFT_direct_channels_remix extension */
	public static inline var DROP_UNMATCHED_SOFT:Int = 0x0001;
	public static inline var REMIX_UNMATCHED_SOFT:Int = 0x0002;
	#end
	#if openfl_flight_native_host
	@:alEnum private static inline final SOURCE_DISTANCE_MODEL:Int = 0x0200;
	@:alEnum private static inline final STEREO_ANGLES:Int = 0x1030;
	#if !lime_openalsoft
	// Public with lime_openalsoft, as stock declares them only for OpenAL Soft
	@:alEnum private static inline final DIRECT_CHANNELS_SOFT:Int = 0x1033;
	@:alEnum private static inline final DROP_UNMATCHED_SOFT:Int = DirectChannelMode.Drop;
	@:alEnum private static inline final REMIX_UNMATCHED_SOFT:Int = DirectChannelMode.Remix;
	#end
	@:alEnum private static inline final FORMAT_QUAD8:Int = 0x1204;
	@:alEnum private static inline final FORMAT_QUAD16:Int = 0x1205;
	@:alEnum private static inline final FORMAT_QUAD32:Int = 0x1206;
	@:alEnum private static inline final FORMAT_REAR8:Int = 0x1207;
	@:alEnum private static inline final FORMAT_REAR16:Int = 0x1208;
	@:alEnum private static inline final FORMAT_REAR32:Int = 0x1209;
	@:alEnum private static inline final FORMAT_51CHN8:Int = 0x120A;
	@:alEnum private static inline final FORMAT_51CHN16:Int = 0x120B;
	@:alEnum private static inline final FORMAT_51CHN32:Int = 0x120C;
	@:alEnum private static inline final FORMAT_61CHN8:Int = 0x120D;
	@:alEnum private static inline final FORMAT_61CHN16:Int = 0x120E;
	@:alEnum private static inline final FORMAT_61CHN32:Int = 0x120F;
	@:alEnum private static inline final FORMAT_71CHN8:Int = 0x1210;
	@:alEnum private static inline final FORMAT_71CHN16:Int = 0x1211;
	@:alEnum private static inline final FORMAT_71CHN32:Int = 0x1212;
	@:alEnum private static inline final FORMAT_MONO_IMA4:Int = 0x1300;
	@:alEnum private static inline final FORMAT_STEREO_IMA4:Int = 0x1301;
	@:alEnum private static inline final FORMAT_MONO_MSADPCM_SOFT:Int = 0x1302;
	@:alEnum private static inline final FORMAT_STEREO_MSADPCM_SOFT:Int = 0x1303;
	@:alEnum private static inline final UNPACK_BLOCK_ALIGNMENT_SOFT:Int = 0x200C;
	@:alEnum private static inline final PACK_BLOCK_ALIGNMENT_SOFT:Int = 0x200D;
	@:alEnum private static inline final GAIN_LIMIT_SOFT:Int = 0x200E;
	@:alEnum private static inline final LOOP_POINTS_SOFT:Int = 0x2015;
	@:alEnum private static inline final FORMAT_QUAD8_LOKI:Int = 0x10004;
	@:alEnum private static inline final FORMAT_QUAD16_LOKI:Int = 0x10005;
	@:alEnum private static inline final FORMAT_MONO_FLOAT32:Int = 0x10010;
	@:alEnum private static inline final FORMAT_STEREO_FLOAT32:Int = 0x10011;
	@:alEnum private static inline final FORMAT_MONO_DOUBLE_EXT:Int = 0x10012;
	@:alEnum private static inline final FORMAT_STEREO_DOUBLE_EXT:Int = 0x10013;
	@:alEnum private static inline final FORMAT_MONO_MULAW_EXT:Int = 0x10014;
	@:alEnum private static inline final FORMAT_STEREO_MULAW_EXT:Int = 0x10015;
	@:alEnum private static inline final FORMAT_MONO_MULAW:Int = FORMAT_MONO_MULAW_EXT;
	@:alEnum private static inline final FORMAT_STEREO_MULAW:Int = FORMAT_STEREO_MULAW_EXT;
	@:alEnum private static inline final FORMAT_MONO_ALAW_EXT:Int = 0x10016;
	@:alEnum private static inline final FORMAT_STEREO_ALAW_EXT:Int = 0x10017;
	@:alEnum private static inline final FORMAT_QUAD_MULAW:Int = 0x10021;
	@:alEnum private static inline final FORMAT_REAR_MULAW:Int = 0x10022;
	@:alEnum private static inline final FORMAT_51CHN_MULAW:Int = 0x10023;
	@:alEnum private static inline final FORMAT_61CHN_MULAW:Int = 0x10024;
	@:alEnum private static inline final FORMAT_71CHN_MULAW:Int = 0x10025;
	@:alEnum private static inline final FORMAT_BFORMAT2D_MULAW:Int = 0x10031;
	@:alEnum private static inline final FORMAT_BFORMAT3D_MULAW:Int = 0x10032;
	@:alEnum private static inline final FORMAT_BFORMAT2D_8:Int = 0x20021;
	@:alEnum private static inline final FORMAT_BFORMAT2D_16:Int = 0x20022;
	@:alEnum private static inline final FORMAT_BFORMAT2D_FLOAT32:Int = 0x20023;
	@:alEnum private static inline final FORMAT_BFORMAT3D_8:Int = 0x20031;
	@:alEnum private static inline final FORMAT_BFORMAT3D_16:Int = 0x20032;
	@:alEnum private static inline final FORMAT_BFORMAT3D_FLOAT32:Int = 0x20033;
	@:alEnum private static inline final AMBISONIC_LAYOUT_SOFT:Int = 0x1997;
	@:alEnum private static inline final AMBISONIC_SCALING_SOFT:Int = 0x1998;
	@:alEnum private static inline final FUMA_SOFT:Int = BFormatLayout.FuMa;
	@:alEnum private static inline final ACN_SOFT:Int = BFormatLayout.ACN;
	@:alEnum private static inline final SN3D_SOFT:Int = BFormatScaling.SN3D;
	@:alEnum private static inline final N3D_SOFT:Int = BFormatScaling.N3D;
	private static inline final SAMPLE_EXTENSIONS = "AL_EXT_ALAW AL_EXT_BFORMAT AL_EXT_DOUBLE AL_EXT_FLOAT32 AL_EXT_IMA4 AL_EXT_MCFORMATS AL_EXT_MULAW "
		+ "AL_EXT_MULAW_BFORMAT AL_EXT_MULAW_MCFORMATS AL_EXT_STEREO_ANGLES AL_EXT_source_distance_model AL_LOKI_quadriphonic AL_SOFT_MSADPCM "
		+ "AL_SOFT_bformat_ex AL_SOFT_block_alignment AL_SOFT_direct_channels AL_SOFT_direct_channels_remix AL_SOFT_gain_clamp_ex AL_SOFT_loop_points";
	#end

	public static function getErrorString():String
	{
		return switch (getError())
		{
			case INVALID_NAME: "INVALID_NAME: Invalid parameter name";
			case INVALID_ENUM: "INVALID_ENUM: Invalid enum value";
			case INVALID_VALUE: "INVALID_VALUE: Invalid parameter value";
			case INVALID_OPERATION: "INVALID_OPERATION: Illegal operation or call";
			case OUT_OF_MEMORY: "OUT_OF_MEMORY: OpenAL has run out of memory";
			default: "";
		}
	}

	public static function getError():Int
	{
		#if openfl_flight_native_host
		final context = ALC.current;
		if (context == null) return INVALID_OPERATION;
		final error = context.alError;
		context.alError = NO_ERROR;
		return error;
		#else
		return NO_ERROR;
		#end
	}

	public static function getIntegerv(param:Int, count:Int = 1):Array<Int>
	{
		#if openfl_flight_native_host
		final context = ALC.current;
		if (context == null) return [];
		if (count < 1)
		{
			setError(INVALID_VALUE);
			return [];
		}
		final result = [getInteger(param)];
		for (_ in 1...count) result.push(0);
		return result;
		#else
		return null;
		#end
	}

	public static function enable(capability:Int):Void
	{
		setCapability(capability, true);
	}

	public static function disable(capability:Int):Void
	{
		setCapability(capability, false);
	}

	public static function isEnabled(capability:Int):Bool
	{
		#if openfl_flight_native_host
		final context = ALC.current;
		if (context != null)
		{
			if (capability == SOURCE_DISTANCE_MODEL) return context.listener.sourceDistanceModelEnabled;
			setError(INVALID_VALUE);
		}
		#end
		return false;
	}

	private static function setCapability(capability:Int, enabled:Bool):Void
	{
		#if openfl_flight_native_host
		final context = ALC.current;
		if (context == null) return;
		if (capability != SOURCE_DISTANCE_MODEL)
		{
			setError(INVALID_VALUE);
			return;
		}
		if (context.listener.sourceDistanceModelEnabled != enabled)
		{
			context.listener.sourceDistanceModelEnabled = enabled;
			context.updateSpatial();
		}
		#end
	}

	public static function distanceModel(distanceModel:Int):Void
	{
		#if openfl_flight_native_host
		final context = ALC.current;
		if (context == null) return;
		if (validDistanceModel(distanceModel))
		{
			context.listener.distanceModel = distanceModel;
			context.updateSpatial();
		}
		else setError(INVALID_VALUE);
		#end
	}

	private static inline function validDistanceModel(model:Int):Bool
		return model == NONE || model >= INVERSE_DISTANCE && model <= EXPONENT_DISTANCE_CLAMPED;

	public static function dopplerFactor(value:Float):Void
	{
		#if openfl_flight_native_host
		if (validPositive(value, true) && ALC.current != null)
		{
			ALC.current.listener.dopplerFactor = value;
			ALC.current.updateSpatial();
		}
		#end
	}

	public static function dopplerVelocity(value:Float):Void
	{
		#if openfl_flight_native_host
		if (validPositive(value, true) && ALC.current != null)
		{
			ALC.current.listener.dopplerVelocity = value;
			ALC.current.updateSpatial();
		}
		#end
	}

	public static function speedOfSound(value:Float):Void
	{
		#if openfl_flight_native_host
		if (validPositive(value, false) && ALC.current != null)
		{
			ALC.current.listener.speedOfSound = value;
			ALC.current.updateSpatial();
		}
		#end
	}

	public static function getFloat(param:Int):Float
	{
		#if openfl_flight_native_host
		final listener = ALC.current?.listener;
		if (listener == null) return 0;
		return switch (param)
		{
			case DOPPLER_FACTOR: listener.dopplerFactor;
			case DOPPLER_VELOCITY: listener.dopplerVelocity;
			case SPEED_OF_SOUND: listener.speedOfSound;
			case DISTANCE_MODEL: listener.distanceModel;
			case GAIN_LIMIT_SOFT: Source.GAIN_LIMIT;
			case SOURCE_DISTANCE_MODEL:
				setError(INVALID_VALUE);
				0;
			default:
				setError(INVALID_ENUM);
				0;
		}
		#else
		return 0;
		#end
	}

	public static function getDouble(param:Int):Float
	{
		return getFloat(param);
	}

	public static function getInteger(param:Int):Int
	{
		return Std.int(getFloat(param));
	}

	public static function getBoolean(param:Int):Bool
	{
		return getFloat(param) != 0;
	}

	public static function getDoublev(param:Int, count:Int = 1):Array<Float>
	{
		return getFloatv(param, count);
	}

	public static function getFloatv(param:Int, count:Int = 1):Array<Float>
	{
		#if openfl_flight_native_host
		if (ALC.current == null) return [];
		if (count < 1)
		{
			setError(INVALID_VALUE);
			return [];
		}
		return copyValues([getFloat(param)], count);
		#else
		return null;
		#end
	}

	public static function getBooleanv(param:Int, count:Int = 1):Array<Bool>
	{
		final values = getFloatv(param, count);
		return values == null ? null : [for (value in values) value != 0];
	}

	public static function listenerf(param:Int, value:Float):Void
	{
		#if openfl_flight_native_host
		final context = ALC.current;
		if (context == null) return;
		switch (param)
		{
			case GAIN:
				if (!validPositive(value, true)) return;
				context.listener.gain = value;
			case METERS_PER_UNIT:
				if (!Math.isFinite(value) || value < 1.1754943508222875e-38 || value > 3.4028234663852886e38)
				{
					setError(INVALID_VALUE);
					return;
				}
				context.listener.metersPerUnit = value;
			default:
				setError(INVALID_ENUM);
				return;
		}
		context.updateSpatial();
		#end
	}

	public static function listeneri(param:Int, value:Int):Void
	{
		#if openfl_flight_native_host
		setError(INVALID_ENUM);
		#end
	}

	public static function listener3f(param:Int, value1:Float, value2:Float, value3:Float):Void
	{
		#if openfl_flight_native_host
		final vector = listenerVector(param);
		if (vector == null) return;
		if (!Math.isFinite(value1) || !Math.isFinite(value2) || !Math.isFinite(value3))
		{
			setError(INVALID_VALUE);
			return;
		}
		vector.setTo(value1, value2, value3);
		ALC.current.updateSpatial();
		#end
	}

	public static function listener3i(param:Int, value1:Int, value2:Int, value3:Int):Void
	{
		listener3f(param, value1, value2, value3);
	}

	public static function listenerfv(param:Int, values:Array<Float>):Void
	{
		#if openfl_flight_native_host
		final context = ALC.current;
		if (context == null) return;
		final count = listenerValueCount(param);
		if (count == 0 || !validListenerValues(values, count)) return;
		switch (param)
		{
			case GAIN: listenerf(param, values[0]);
			case METERS_PER_UNIT: listenerf(param, values[0]);
			case POSITION, VELOCITY: listener3f(param, values[0], values[1], values[2]);
			case ORIENTATION:
				context.listener.setOrientation(values);
				context.updateSpatial();
		}
		#end
	}

	public static function listeneriv(param:Int, values:Array<Int>):Void
	{
		#if openfl_flight_native_host
		if (param == GAIN || param == METERS_PER_UNIT)
		{
			setError(INVALID_ENUM);
			return;
		}
		listenerfv(param, values == null ? null : [for (value in values) value * 1.0]);
		#end
	}

	public static function getListenerf(param:Int):Float
	{
		#if openfl_flight_native_host
		final listener = ALC.current?.listener;
		if (listener == null) return 0;
		if (param == GAIN) return listener.gain;
		if (param == METERS_PER_UNIT) return listener.metersPerUnit;
		setError(INVALID_ENUM);
		#end
		return 0;
	}

	public static function getListeneri(param:Int):Int
	{
		#if openfl_flight_native_host
		setError(INVALID_ENUM);
		#end
		return 0;
	}

	public static function getListener3f(param:Int):Array<Float>
	{
		#if openfl_flight_native_host
		final vector = listenerVector(param);
		// A query OpenAL refuses gives zeros, as OpenAL Soft writes none of the values it was given, which Lime zeroes
		return vector == null ? [0.0, 0.0, 0.0] : vectorValues(vector);
		#else
		return null;
		#end
	}

	public static function getListener3i(param:Int):Array<Int>
	{
		final values = getListener3f(param);
		return values == null ? null : [for (value in values) Std.int(value)];
	}

	public static function getListenerfv(param:Int, count:Int = 1):Array<Float>
	{
		#if openfl_flight_native_host
		final listener = ALC.current?.listener;
		if (listener == null) return [];
		if (count < 1)
		{
			setError(INVALID_VALUE);
			return [];
		}
		return switch (param)
		{
			case GAIN: copyValues([listener.gain], count);
			case METERS_PER_UNIT: copyValues([listener.metersPerUnit], count);
			case POSITION, VELOCITY: copyValues(getListener3f(param), count);
			case ORIENTATION: copyValues(vectorValues(listener.forward).concat(vectorValues(listener.up)), count);
			default:
				setError(INVALID_ENUM);
				copyValues([], count);
		}
		#else
		return null;
		#end
	}

	public static function getListeneriv(param:Int, count:Int = 1):Array<Int>
	{
		#if openfl_flight_native_host
		if (param == GAIN || param == METERS_PER_UNIT)
		{
			setError(INVALID_ENUM);
			return count < 1 ? [] : [for (_ in 0...count) 0];
		}
		#end
		final values = getListenerfv(param, count);
		return values == null ? null : [for (value in values) Std.int(value)];
	}

	#if openfl_flight_native_host
	private static function validPositive(value:Float, allowZero:Bool):Bool
	{
		if (Math.isFinite(value) && (value > 0 || allowZero && value == 0)) return true;
		setError(INVALID_VALUE);
		return false;
	}

	private static function listenerVector(param:Int):Vector4
	{
		final listener = ALC.current?.listener;
		if (listener == null) return null;
		return switch (param)
		{
			case POSITION: listener.position;
			case VELOCITY: listener.velocity;
			default:
				setError(INVALID_ENUM);
				null;
		}
	}

	private static function listenerValueCount(param:Int):Int
	{
		return switch (param)
		{
			case GAIN: 1;
			case METERS_PER_UNIT: 1;
			case POSITION, VELOCITY: 3;
			case ORIENTATION: 6;
			default:
				setError(INVALID_ENUM);
				0;
		}
	}

	private static function validListenerValues(values:Array<Float>, count:Int):Bool
	{
		if (values == null || values.length < count)
		{
			setError(INVALID_VALUE);
			return false;
		}
		for (i in 0...count)
		{
			if (!Math.isFinite(values[i]))
			{
				setError(INVALID_VALUE);
				return false;
			}
		}
		return true;
	}

	private static function vectorValues(value:Vector4):Array<Float> return [value.x, value.y, value.z];

	private static function copyValues(values:Array<Float>, count:Int):Array<Float>
	{
		return [for (i in 0...count) i < values.length ? values[i] : 0];
	}
	#end

	public static function getString(param:Int):String
	{
		#if openfl_flight_native_host
		return switch (param)
		{
			case NO_ERROR: "No Error";
			case INVALID_NAME: "Invalid Name";
			case INVALID_ENUM: "Invalid Enum";
			case INVALID_VALUE: "Invalid Value";
			case INVALID_OPERATION: "Invalid Operation";
			case OUT_OF_MEMORY: "Out of Memory";
			// What stock Lime 8.4.0 reports, whose OpenAL is OpenAL Soft (lime-openalsoft): read from a stock 8.4.0 HashLink
			// application with ALSOFT_DRIVERS=null as "OpenAL Community", "OpenAL Soft" and "1.1 ALSOFT 1.25.2"
			case VENDOR if (ALC.current != null): "OpenAL Community";
			case VERSION if (ALC.current != null): "1.1 ALSOFT 1.25.2";
			case RENDERER if (ALC.current != null): "OpenAL Soft";
			case EXTENSIONS if (ALC.current != null): SAMPLE_EXTENSIONS;
			default:
				setError(INVALID_ENUM);
				null;
		}
		#else
		return null;
		#end
	}

	#if openfl_flight_native_host
	private static function setError(error:Int):Void
	{
		final context = ALC.current;
		if (context != null && context.alError == NO_ERROR) context.alError = error;
	}
	#end

	public static function createEffect():ALEffect
	{
		#if openfl_flight_native_host
		final owner = ALC.current?.device.effectOwner;
		return owner == null ? null : new ALEffect(new Effect(owner));
		#else
		return null;
		#end
	}

	public static function isEffect(effect:ALEffect):Bool
	{
		#if openfl_flight_native_host
		return findEffect(effect) != null;
		#else
		return false;
		#end
	}

	public static function effecti(effect:CFFIPointer, param:Int, value:Int):Void
	{
		#if openfl_flight_native_host
		final handle = findEffect(effect);
		if (handle == null) setError(INVALID_NAME);
		else if (param != EFFECT_TYPE) setError(INVALID_ENUM);
		else if (value != EFFECT_NULL && value != EFFECT_ECHO) setError(INVALID_VALUE);
		else handle.setType(value);
		#end
	}

	public static function effectf(effect:CFFIPointer, param:Int, value:Float):Void
	{
		#if openfl_flight_native_host
		final handle = findEffect(effect);
		setError(handle == null ? INVALID_NAME : handle.setParameter(param, value));
		#end
	}

	public static function effectiv(effect:CFFIPointer, param:Int, values:Array<Int>):Void
	{
		#if openfl_flight_native_host
		if (hasValues(values?.length, 1)) effecti(effect, param, values[0]);
		#end
	}

	public static function effectfv(effect:CFFIPointer, param:Int, values:Array<Float>):Void
	{
		#if openfl_flight_native_host
		if (hasValues(values?.length, 1)) effectf(effect, param, values[0]);
		#end
	}

	public static function createAux():ALAuxiliaryEffectSlot
	{
		#if openfl_flight_native_host
		final context = ALC.current;
		if (context == null) return null;
		final nativeSlot = AudioDevice.desktop?.openAuxiliarySlot();
		if (nativeSlot == null)
		{
			setError(OUT_OF_MEMORY);
			return null;
		}
		final slot = context.createAuxiliarySlot(nativeSlot);
		if (slot != null) return new ALAuxiliaryEffectSlot(slot);
		nativeSlot.close();
		setError(OUT_OF_MEMORY);
		return null;
		#else
		return null;
		#end
	}

	public static function isAux(aux:ALAuxiliaryEffectSlot):Bool
	{
		#if openfl_flight_native_host
		return findAux(aux) != null;
		#else
		return false;
		#end
	}

	public static function auxi(aux:CFFIPointer, param:Int, value:Dynamic):Void
	{
		#if openfl_flight_native_host
		final slot = findAux(aux);
		if (slot == null)
		{
			setError(INVALID_NAME);
			return;
		}
		switch (param)
		{
			case EFFECTSLOT_EFFECT:
				final detach = isNullHandle(value);
				final effect = detach ? null : findEffect(cast value);
				if (effect == null && !detach) setError(INVALID_VALUE);
				else slot.setEffect(effect);
			case EFFECTSLOT_AUXILIARY_SEND_AUTO:
				if (!Std.isOfType(value, Int) || (value != FALSE && value != TRUE)) setError(INVALID_VALUE);
				else slot.setAutomatic(value == TRUE);
			default:
				setError(INVALID_ENUM);
		}
		#end
	}

	public static function auxf(aux:CFFIPointer, param:Int, value:Float):Void
	{
		#if openfl_flight_native_host
		final slot = findAux(aux);
		if (slot == null) setError(INVALID_NAME);
		else if (param != EFFECTSLOT_GAIN) setError(INVALID_ENUM);
		else if (!Math.isFinite(value) || value < 0 || value > 1) setError(INVALID_VALUE);
		else slot.setGain(value);
		#end
	}

	public static function auxiv(aux:CFFIPointer, param:Int, values:Array<Int>):Void
	{
		#if openfl_flight_native_host
		if (hasValues(values?.length, 1)) auxi(aux, param, values[0]);
		#end
	}

	public static function auxfv(aux:CFFIPointer, param:Int, values:Array<Float>):Void
	{
		#if openfl_flight_native_host
		if (hasValues(values?.length, 1)) auxf(aux, param, values[0]);
		#end
	}

	public static function removeSend(source:ALSource, index:Int)
	{
		#if openfl_flight_native_host
		source3i(source, AUXILIARY_SEND_FILTER, null, index, FILTER_NULL);
		#end
	}

	#if openfl_flight_native_host
	private static function findEffect(effect:CFFIPointer):Effect
	{
		final handle = Std.downcast((effect : Dynamic), Effect);
		return handle != null && !handle.deleted && handle.owner == ALC.current?.device.effectOwner ? handle : null;
	}

	private static function findAux(aux:CFFIPointer):AuxiliarySlot
	{
		final slot = Std.downcast((aux : Dynamic), AuxiliarySlot);
		return slot != null && ALC.current?.auxiliarySlots.get(slot.name) == slot ? slot : null;
	}
	#end

	public static function createFilter():ALFilter
	{
		#if openfl_flight_native_host
		final device = ALC.current?.device;
		if (device == null) return null;
		final filter = device.createNamedFilter();
		if (filter != null) return new ALFilter(filter);
		setError(OUT_OF_MEMORY);
		return null;
		#else
		return null;
		#end
	}

	public static function isFilter(filter:ALFilter):Bool
	{
		#if openfl_flight_native_host
		return findFilter(filter) != null;
		#else
		return false;
		#end
	}

	public static function getFilteri(filter:ALFilter, param:Int):Int
	{
		#if openfl_flight_native_host
		final handle = requireFilter(filter);
		if (handle == null) return 0;
		if (param == FILTER_TYPE) return handle.type;
		setError(INVALID_ENUM);
		#end
		return 0;
	}

	public static function filteri(filter:ALFilter, param:Int, value:Dynamic):Void
	{
		#if openfl_flight_native_host
		final handle = requireFilter(filter);
		if (handle == null) return;
		if (param != FILTER_TYPE)
		{
			setError(INVALID_ENUM);
			return;
		}
		if (!Std.isOfType(value, Int) || value < FILTER_NULL || value > FILTER_BANDPASS)
		{
			setError(INVALID_VALUE);
			return;
		}
		handle.setType(value);
		#end
	}

	public static function filterf(filter:ALFilter, param:Int, value:Float):Void
	{
		#if openfl_flight_native_host
		final handle = requireFilter(filter);
		if (handle == null) return;
		final last = handle.type == FILTER_BANDPASS ? BANDPASS_GAINHF : LOWPASS_GAINHF;
		if (handle.type == FILTER_NULL || param < LOWPASS_GAIN || param > last)
		{
			setError(INVALID_ENUM);
			return;
		}
		if (!Math.isFinite(value) || value < 0 || value > 1)
		{
			setError(INVALID_VALUE);
			return;
		}
		if (param == LOWPASS_GAIN) handle.gain = value;
		else if (handle.type == FILTER_LOWPASS || param == BANDPASS_GAINHF) handle.gainHF = value;
		else handle.gainLF = value;
		#end
	}

	public static function removeDirectFilter(source:ALSource)
	{
		#if openfl_flight_native_host
		sourcei(source, DIRECT_FILTER, null);
		#end
	}

	#if openfl_flight_native_host
	private static function findFilter(filter:ALFilter):Filter
	{
		final handle = Std.downcast((filter : Dynamic), Filter);
		final device = ALC.current?.device;
		return handle != null && device != null && handle.owner == device.filterOwner && device.filters.get(handle.name) == handle ? handle : null;
	}

	private static function requireFilter(filter:ALFilter):Filter
	{
		final handle = findFilter(filter);
		if (handle == null) setError(INVALID_NAME);
		return handle;
	}
	#end

	public static function createBuffer():ALBuffer
	{
		#if openfl_flight_native_host
		final context = ALC.current;
		if (context == null) return null;
		return new ALBuffer(context.device.createBuffer());
		#else
		return null;
		#end
	}

	@:deprecated("genBuffer has been renamed to 'createBuffer' for consistency with OpenGL")
	public static function genBuffer():ALBuffer
	{
		return createBuffer();
	}

	public static function genBuffers(n:Int):Array<ALBuffer>
	{
		#if openfl_flight_native_host
		if (ALC.current == null) return [];
		if (n < 0)
		{
			setError(INVALID_VALUE);
			return [];
		}
		return [for (_ in 0...n) createBuffer()];
		#else
		return null;
		#end
	}

	/**
		Deletes an auxiliary effect slot that `createAux` made. Without this, Lime
		deletes it once it is garbage collected. It does nothing where there is no
		OpenAL.
	**/
	public static function deleteAux(aux:ALAuxiliaryEffectSlot):Void
	{
		#if openfl_flight_native_host
		if (isNullHandle(aux)) return;
		final slot = findAux(aux);
		if (slot == null)
		{
			setError(INVALID_NAME);
			return;
		}
		// As OpenAL, a slot a source still sends to stays
		final context = ALC.current;
		for (source in context.sources.keys())
		{
			if (source.sendsTo(slot))
			{
				setError(INVALID_OPERATION);
				return;
			}
		}
		context.auxiliarySlots.remove(slot.name);
		slot.nativeSlot.close();
		#end
	}

	public static function deleteBuffer(buffer:ALBuffer):Void
	{
		#if openfl_flight_native_host
		// As stock, which frees the buffer's handle and calls OpenAL only for one still live: deleting one already
		// deleted is not an error the application sees
		if (buffer == null || !isBuffer(buffer)) return;
		#end
		deleteBuffers([buffer]);
	}

	public static function deleteBuffers(buffers:Array<ALBuffer>):Void
	{
		#if openfl_flight_native_host
		final context = ALC.current;
		if (context == null) return;
		if (buffers == null)
		{
			setError(INVALID_VALUE);
			return;
		}
		final selected = new Array<PCMBuffer>();
		for (buffer in buffers)
		{
			final handle = findBuffer(buffer);
			if (handle == null)
			{
				if ((buffer : Dynamic) == null) continue;
				setError(INVALID_NAME);
				return;
			}
			if (handle.references != 0)
			{
				setError(INVALID_OPERATION);
				return;
			}
			selected.push(handle);
		}
		for (handle in selected)
		{
			context.device.buffers.remove(handle.name);
			handle.bytes = null;
		}
		#end
	}

	public static function isBuffer(buffer:ALBuffer):Bool
	{
		#if openfl_flight_native_host
		return findBuffer(buffer) != null;
		#else
		return false;
		#end
	}

	public static function bufferData(buffer:ALBuffer, format:Int, data:ArrayBufferView, size:Int, freq:Int):Void
	{
		#if openfl_flight_native_host
		final handle = requireBuffer(buffer);
		if (handle == null) return;
		if (handle.references != 0)
		{
			setError(INVALID_OPERATION);
			return;
		}
		final layout = switch (format)
		{
			case FORMAT_MONO8: {channels: PCMChannels.Mono, encoding: PCMEncoding.Unsigned8};
			case FORMAT_STEREO8: {channels: PCMChannels.Stereo, encoding: PCMEncoding.Unsigned8};
			case FORMAT_MONO16: {channels: PCMChannels.Mono, encoding: PCMEncoding.Signed16};
			case FORMAT_STEREO16: {channels: PCMChannels.Stereo, encoding: PCMEncoding.Signed16};
			case FORMAT_MONO_FLOAT32: {channels: PCMChannels.Mono, encoding: PCMEncoding.Float32};
			case FORMAT_STEREO_FLOAT32: {channels: PCMChannels.Stereo, encoding: PCMEncoding.Float32};
			case FORMAT_MONO_DOUBLE_EXT: {channels: PCMChannels.Mono, encoding: PCMEncoding.Float64};
			case FORMAT_STEREO_DOUBLE_EXT: {channels: PCMChannels.Stereo, encoding: PCMEncoding.Float64};
			case FORMAT_MONO_MULAW_EXT: {channels: PCMChannels.Mono, encoding: PCMEncoding.MuLaw};
			case FORMAT_STEREO_MULAW_EXT: {channels: PCMChannels.Stereo, encoding: PCMEncoding.MuLaw};
			case FORMAT_MONO_ALAW_EXT: {channels: PCMChannels.Mono, encoding: PCMEncoding.ALaw};
			case FORMAT_STEREO_ALAW_EXT: {channels: PCMChannels.Stereo, encoding: PCMEncoding.ALaw};
			case FORMAT_MONO_IMA4: {channels: PCMChannels.Mono, encoding: PCMEncoding.Ima4};
			case FORMAT_STEREO_IMA4: {channels: PCMChannels.Stereo, encoding: PCMEncoding.Ima4};
			case FORMAT_MONO_MSADPCM_SOFT: {channels: PCMChannels.Mono, encoding: PCMEncoding.MsAdpcm};
			case FORMAT_STEREO_MSADPCM_SOFT: {channels: PCMChannels.Stereo, encoding: PCMEncoding.MsAdpcm};
			case FORMAT_REAR8: {channels: PCMChannels.Rear, encoding: PCMEncoding.Unsigned8};
			case FORMAT_REAR16: {channels: PCMChannels.Rear, encoding: PCMEncoding.Signed16};
			case FORMAT_REAR32: {channels: PCMChannels.Rear, encoding: PCMEncoding.Float32};
			case FORMAT_REAR_MULAW: {channels: PCMChannels.Rear, encoding: PCMEncoding.MuLaw};
			case FORMAT_QUAD8, FORMAT_QUAD8_LOKI: {channels: PCMChannels.Quad, encoding: PCMEncoding.Unsigned8};
			case FORMAT_QUAD16, FORMAT_QUAD16_LOKI: {channels: PCMChannels.Quad, encoding: PCMEncoding.Signed16};
			case FORMAT_QUAD32: {channels: PCMChannels.Quad, encoding: PCMEncoding.Float32};
			case FORMAT_QUAD_MULAW: {channels: PCMChannels.Quad, encoding: PCMEncoding.MuLaw};
			case FORMAT_51CHN8: {channels: PCMChannels.Surround51, encoding: PCMEncoding.Unsigned8};
			case FORMAT_51CHN16: {channels: PCMChannels.Surround51, encoding: PCMEncoding.Signed16};
			case FORMAT_51CHN32: {channels: PCMChannels.Surround51, encoding: PCMEncoding.Float32};
			case FORMAT_51CHN_MULAW: {channels: PCMChannels.Surround51, encoding: PCMEncoding.MuLaw};
			case FORMAT_61CHN8: {channels: PCMChannels.Surround61, encoding: PCMEncoding.Unsigned8};
			case FORMAT_61CHN16: {channels: PCMChannels.Surround61, encoding: PCMEncoding.Signed16};
			case FORMAT_61CHN32: {channels: PCMChannels.Surround61, encoding: PCMEncoding.Float32};
			case FORMAT_61CHN_MULAW: {channels: PCMChannels.Surround61, encoding: PCMEncoding.MuLaw};
			case FORMAT_71CHN8: {channels: PCMChannels.Surround71, encoding: PCMEncoding.Unsigned8};
			case FORMAT_71CHN16: {channels: PCMChannels.Surround71, encoding: PCMEncoding.Signed16};
			case FORMAT_71CHN32: {channels: PCMChannels.Surround71, encoding: PCMEncoding.Float32};
			case FORMAT_71CHN_MULAW: {channels: PCMChannels.Surround71, encoding: PCMEncoding.MuLaw};
			case FORMAT_BFORMAT2D_8: {channels: PCMChannels.BFormat2D, encoding: PCMEncoding.Unsigned8};
			case FORMAT_BFORMAT2D_16: {channels: PCMChannels.BFormat2D, encoding: PCMEncoding.Signed16};
			case FORMAT_BFORMAT2D_FLOAT32: {channels: PCMChannels.BFormat2D, encoding: PCMEncoding.Float32};
			case FORMAT_BFORMAT2D_MULAW: {channels: PCMChannels.BFormat2D, encoding: PCMEncoding.MuLaw};
			case FORMAT_BFORMAT3D_8: {channels: PCMChannels.BFormat3D, encoding: PCMEncoding.Unsigned8};
			case FORMAT_BFORMAT3D_16: {channels: PCMChannels.BFormat3D, encoding: PCMEncoding.Signed16};
			case FORMAT_BFORMAT3D_FLOAT32: {channels: PCMChannels.BFormat3D, encoding: PCMEncoding.Float32};
			case FORMAT_BFORMAT3D_MULAW: {channels: PCMChannels.BFormat3D, encoding: PCMEncoding.MuLaw};
			default: null;
		}
		if (layout == null)
		{
			setError(INVALID_ENUM);
			return;
		}
		final channels = layout.channels.count();
		final blockFrames = layout.encoding.uploadBlockFrames(handle.unpackAlignment);
		final blockBytes = layout.encoding.uploadBlockBytes(channels, blockFrames);
		if (freq <= 0 || size < 0 || blockFrames == 0 || size % blockBytes != 0
			|| (size > 0 && (data == null || data.buffer == null || data.byteOffset < 0 || size > data.byteLength
				|| size > data.buffer.length - data.byteOffset)))
		{
			setError(INVALID_VALUE);
			return;
		}
		final compressed = layout.encoding.isBlockCompressed();
		final blocks = size / blockBytes;
		if (compressed && blocks * blockFrames * channels * 2 > 0x7fffffff)
		{
			setError(OUT_OF_MEMORY);
			return;
		}
		handle.bytes = if (size == 0) null else if (compressed)
			ADPCM.decode(layout.encoding, data.buffer, data.byteOffset, Std.int(blocks), blockFrames, channels)
		else data.buffer.sub(data.byteOffset, size);
		handle.frequency = freq;
		handle.channelLayout = layout.channels;
		handle.encoding = layout.encoding;
		handle.encodedBlockFrames = compressed ? blockFrames : 1;
		handle.encodedBlockBytes = compressed ? blockBytes : channels * (layout.encoding.bitDepth() >> 3);
		handle.loopStart = 0;
		handle.loopEnd = handle.frames;
		#end
	}

	public static function getEnumValue(ename:String):Int
	{
		#if openfl_flight_native_host
		if (ALC.current != null && ename != null) return lime._internal.macros.OpenALEnums.lookup(ename);
		#end
		return 0;
	}

	@:dox(hide) @:noCompletion public static function getParameter(param:Int):Dynamic
	{
		return null;
	}

	public static function getProcAddress(fname:String):Dynamic
	{
		#if (hl || cpp)
		// Flight's mixer does not export a native OpenAL procedure table.
		return 0.0;
		#else
		return null;
		#end
	}

	public static function isExtensionPresent(extname:String):Bool
	{
		#if openfl_flight_native_host
		return ALC.current != null && extname != null && SAMPLE_EXTENSIONS.toLowerCase().split(" ").contains(extname.toLowerCase());
		#else
		return false;
		#end
	}

	public static function buffer3f(buffer:ALBuffer, param:Int, value1:Float, value2:Float, value3:Float):Void
	{
		rejectBufferParameter(buffer);
	}

	public static function buffer3i(buffer:ALBuffer, param:Int, value1:Int, value2:Int, value3:Int):Void
	{
		rejectBufferParameter(buffer);
	}

	public static function bufferf(buffer:ALBuffer, param:Int, value:Float):Void
	{
		rejectBufferParameter(buffer);
	}

	public static function bufferfv(buffer:ALBuffer, param:Int, values:Array<Float>):Void
	{
		rejectBufferParameter(buffer);
	}

	public static function bufferi(buffer:ALBuffer, param:Int, value:Int):Void
	{
		#if openfl_flight_native_host
		final handle = requireBuffer(buffer);
		if (handle != null) setBufferProperty(handle, param, value);
		#end
	}

	public static function bufferiv(buffer:ALBuffer, param:Int, values:Array<Int>):Void
	{
		#if openfl_flight_native_host
		final handle = requireBuffer(buffer);
		if (handle == null) return;
		if (param != LOOP_POINTS_SOFT)
		{
			setBufferProperty(handle, param, values != null && values.length > 0 ? values[0] : -1);
			return;
		}
		if (handle.references != 0)
		{
			setError(INVALID_OPERATION);
			return;
		}
		if (values == null || values.length < 2 || values[0] < 0 || values[1] <= values[0] || values[1] > handle.frames)
		{
			setError(INVALID_VALUE);
			return;
		}
		handle.loopStart = values[0];
		handle.loopEnd = values[1];
		#end
	}

	public static function getBufferi(buffer:ALBuffer, param:Int):Int
	{
		#if openfl_flight_native_host
		final handle = requireBuffer(buffer);
		return handle == null ? 0 : bufferMetadata(handle, param);
		#else
		return 0;
		#end
	}

	public static function getBufferiv(buffer:ALBuffer, param:Int, count:Int = 1):Array<Int>
	{
		#if openfl_flight_native_host
		if (!validBufferCount(count)) return [];
		final handle = requireBuffer(buffer);
		final values = if (handle == null) [] else if (param == LOOP_POINTS_SOFT) [handle.loopStart, handle.loopEnd] else [bufferMetadata(handle, param)];
		return [for (i in 0...count) i < values.length ? values[i] : 0];
		#else
		return null;
		#end
	}

	public static function getBuffer3f(buffer:ALBuffer, param:Int):Array<Float>
	{
		return getBufferfv(buffer, param, 3);
	}

	public static function getBuffer3i(buffer:ALBuffer, param:Int):Array<Int>
	{
		#if openfl_flight_native_host
		rejectBufferParameter(buffer);
		return [0, 0, 0];
		#else
		return null;
		#end
	}

	public static function getBufferf(buffer:ALBuffer, param:Int):Float
	{
		rejectBufferParameter(buffer);
		return 0;
	}

	public static function getBufferfv(buffer:ALBuffer, param:Int, count:Int = 1):Array<Float>
	{
		#if openfl_flight_native_host
		if (!validBufferCount(count)) return [];
		rejectBufferParameter(buffer);
		return [for (_ in 0...count) 0.0];
		#else
		return null;
		#end
	}

	private static function rejectBufferParameter(buffer:ALBuffer):Void
	{
		#if openfl_flight_native_host
		if (requireBuffer(buffer) != null) setError(INVALID_ENUM);
		#end
	}

	#if openfl_flight_native_host
	private static function validBufferCount(count:Int):Bool
	{
		if (count > 0) return true;
		setError(INVALID_VALUE);
		return false;
	}

	private static function setBufferProperty(buffer:PCMBuffer, param:Int, value:Int):Void
	{
		switch (param)
		{
			case UNPACK_BLOCK_ALIGNMENT_SOFT if (value >= 0): buffer.unpackAlignment = value;
			case PACK_BLOCK_ALIGNMENT_SOFT if (value >= 0): buffer.packAlignment = value;
			case UNPACK_BLOCK_ALIGNMENT_SOFT, PACK_BLOCK_ALIGNMENT_SOFT: setError(INVALID_VALUE);
			case AMBISONIC_LAYOUT_SOFT, AMBISONIC_SCALING_SOFT if (buffer.references != 0): setError(INVALID_OPERATION);
			case AMBISONIC_LAYOUT_SOFT if (value == FUMA_SOFT || value == ACN_SOFT): buffer.ambisonicLayout = value;
			case AMBISONIC_SCALING_SOFT if (value == FUMA_SOFT || value == SN3D_SOFT || value == N3D_SOFT): buffer.ambisonicScaling = value;
			case AMBISONIC_LAYOUT_SOFT, AMBISONIC_SCALING_SOFT: setError(INVALID_VALUE);
			default: setError(INVALID_ENUM);
		}
	}

	private static function bufferMetadata(buffer:PCMBuffer, param:Int):Int
	{
		return switch (param)
		{
			case FREQUENCY: buffer.frequency;
			case CHANNELS: buffer.channels;
			case BITS: buffer.bits;
			case SIZE: buffer.size;
			case UNPACK_BLOCK_ALIGNMENT_SOFT: buffer.unpackAlignment;
			case PACK_BLOCK_ALIGNMENT_SOFT: buffer.packAlignment;
			case AMBISONIC_LAYOUT_SOFT: buffer.ambisonicLayout;
			case AMBISONIC_SCALING_SOFT: buffer.ambisonicScaling;
			default:
				setError(INVALID_ENUM);
				0;
		}
	}
	#end

	public static function createSource():ALSource
	{
		#if openfl_flight_native_host
		final context = ALC.current;
		if (context == null) return null;
		final source = new Source(context.listener);
		source.setDevicePaused(context.device.paused);
		context.sources.set(source, true);
		return new ALSource(source);
		#else
		return null;
		#end
	}

	@:deprecated("genSource has been renamed to 'createSource' for consistency with OpenGL")
	public static function genSource():ALSource
	{
		return createSource();
	}

	public static function genSources(n:Int):Array<ALSource>
	{
		#if openfl_flight_native_host
		if (ALC.current == null) return [];
		if (n < 0)
		{
			setError(INVALID_VALUE);
			return [];
		}
		return [for (_ in 0...n) createSource()];
		#else
		return null;
		#end
	}

	/**
		Deletes an effect that `createEffect` made. Without this, Lime deletes it
		once it is garbage collected. It does nothing where there is no OpenAL.
	**/
	public static function deleteEffect(effect:ALEffect):Void
	{
		#if openfl_flight_native_host
		if (isNullHandle(effect)) return;
		final handle = findEffect(effect);
		// Slots copy an effect's parameters when it is attached, so the slots that use it keep them
		if (handle == null) setError(INVALID_NAME);
		else handle.deleted = true;
		#end
	}

	/**
		Deletes a filter that `createFilter` made. Without this, Lime deletes it
		once it is garbage collected. It does nothing where there is no OpenAL.
	**/
	public static function deleteFilter(filter:ALFilter):Void
	{
		#if openfl_flight_native_host
		if (isNullHandle(filter)) return;
		final handle = findFilter(filter);
		// Sources copy a filter's parameters when it is attached, so the sources that use it keep them
		if (handle == null) setError(INVALID_NAME);
		else ALC.current.device.filters.remove(handle.name);
		#end
	}

	public static function deleteSource(source:ALSource):Void
	{
		#if openfl_flight_native_host
		// As stock, which frees the source's handle and calls OpenAL only for one still live: deleting one already
		// deleted is not an error the application sees
		if (source == null || !isSource(source)) return;
		#end
		deleteSources([source]);
	}

	public static function deleteSources(sources:Array<ALSource>):Void
	{
		#if openfl_flight_native_host
		final context = ALC.current;
		if (context == null) return;
		final selected = requireSources(sources);
		if (selected == null) return;
		for (source in selected)
			if (context.sources.remove(source)) source.dispose();
		#end
	}

	public static function isSource(source:ALSource):Bool
	{
		#if openfl_flight_native_host
		return findSource(source) != null;
		#else
		return false;
		#end
	}

	public static function sourcePlay(source:ALSource):Void
	{
		#if openfl_flight_native_host
		requireSource(source)?.play();
		#end
	}

	public static function sourcePlayv(sources:Array<ALSource>):Void
	{
		#if openfl_flight_native_host
		final selected = requireSources(sources);
		if (selected != null) for (source in selected) source.play();
		#end
	}

	public static function sourcePause(source:ALSource):Void
	{
		#if openfl_flight_native_host
		requireSource(source)?.pause();
		#end
	}

	public static function sourcePausev(sources:Array<ALSource>):Void
	{
		#if openfl_flight_native_host
		final selected = requireSources(sources);
		if (selected != null) for (source in selected) source.pause();
		#end
	}

	public static function sourceStop(source:ALSource):Void
	{
		#if openfl_flight_native_host
		requireSource(source)?.stop();
		#end
	}

	public static function sourceStopv(sources:Array<ALSource>):Void
	{
		#if openfl_flight_native_host
		final selected = requireSources(sources);
		if (selected != null) for (source in selected) source.stop();
		#end
	}

	public static function sourceRewind(source:ALSource):Void
	{
		#if openfl_flight_native_host
		requireSource(source)?.rewind();
		#end
	}

	public static function sourceRewindv(sources:Array<ALSource>):Void
	{
		#if openfl_flight_native_host
		final selected = requireSources(sources);
		if (selected != null) for (source in selected) source.rewind();
		#end
	}

	public static function sourceQueueBuffer(source:ALSource, buffer:ALBuffer):Void
	{
		sourceQueueBuffers(source, 1, [buffer]);
	}

	public static function sourceQueueBuffers(source:ALSource, nb:Int, buffers:Array<ALBuffer>):Void
	{
		#if openfl_flight_native_host
		final handle = requireSource(source);
		if (handle == null || nb == 0) return;
		if (nb < 0 || buffers == null || nb > buffers.length)
		{
			setError(INVALID_VALUE);
			return;
		}
		if (handle.type == STATIC)
		{
			setError(INVALID_OPERATION);
			return;
		}
		final selected = new Array<PCMBuffer>();
		var format = handle.format;
		for (i in 0...nb)
		{
			final buffer = requireBuffer(buffers[i]);
			if (buffer == null) return;
			if (buffer.frequency > 0)
			{
				if (format == null) format = buffer;
				else if (!buffer.canQueueWith(format))
				{
					setError(INVALID_OPERATION);
					return;
				}
			}
			selected.push(buffer);
		}
		handle.enqueue(selected);
		#end
	}

	public static function sourceUnqueueBuffer(source:ALSource):ALBuffer
	{
		#if openfl_flight_native_host
		final removed = sourceUnqueueBuffers(source, 1);
		return removed.length == 0 ? null : removed[0];
		#else
		return cast 0;
		#end
	}

	public static function sourceUnqueueBuffers(source:ALSource, nb:Int):Array<ALBuffer>
	{
		#if openfl_flight_native_host
		final handle = requireSource(source);
		if (handle == null || nb == 0) return [];
		if (nb < 0 || nb > handle.processed)
		{
			setError(INVALID_VALUE);
			return [];
		}
		return [for (buffer in handle.dequeue(nb)) new ALBuffer(buffer)];
		#else
		return null;
		#end
	}

	public static function sourcei(source:ALSource, param:Int, value:Dynamic):Void
	{
		#if openfl_flight_native_host
		final handle = requireSource(source);
		if (handle == null) return;
		switch (param)
		{
			case DIRECT_FILTER:
				final detach = isNullHandle(value);
				final filter = detach ? null : findFilter(cast value);
				if (filter == null && !detach) setError(INVALID_VALUE);
				else handle.setDirectFilter(filter);
			case BUFFER:
				final detach = isNullHandle(value);
				attachBuffer(handle, detach ? null : findBuffer(cast value), detach);
			default:
				if (!Std.isOfType(value, Int)) setError(INVALID_VALUE);
				else writeScalar(handle, param, value);
		}
		#end
	}

	public static function sourcef(source:ALSource, param:Int, value:Float):Void
	{
		#if openfl_flight_native_host
		final handle = requireSource(source);
		if (handle != null) writeScalar(handle, param, value);
		#end
	}

	public static function source3f(source:ALSource, param:Int, value1:Float, value2:Float, value3:Float):Void
	{
		#if openfl_flight_native_host
		final handle = requireSource(source);
		if (handle == null) return;
		if (!Math.isFinite(value1) || !Math.isFinite(value2) || !Math.isFinite(value3))
		{
			setError(INVALID_VALUE);
			return;
		}
		switch (param)
		{
			case POSITION: handle.position.setTo(value1, value2, value3);
			case DIRECTION: handle.direction.setTo(value1, value2, value3);
			case VELOCITY: handle.velocity.setTo(value1, value2, value3);
			default:
				setError(INVALID_ENUM);
				return;
		}
		handle.updateSpatial();
		#end
	}

	public static function source3i(source:ALSource, param:Int, value1:Dynamic, value2:Int, value3:Int):Void
	{
		#if openfl_flight_native_host
		if (param == AUXILIARY_SEND_FILTER)
		{
			final handle = requireSource(source);
			if (handle == null) return;
			final detach = isNullHandle(value1);
			final context = ALC.current;
			final slot = if (detach) null else if (Std.isOfType(value1, Int)) context.auxiliarySlots.get(value1) else findAux(cast value1);
			if (value2 < 0 || value2 >= context.device.auxiliarySends || slot == null && !detach)
			{
				setError(INVALID_VALUE);
				return;
			}
			final filter = value3 == FILTER_NULL ? null : context.device.filters.get(value3);
			if (filter == null && value3 != FILTER_NULL) setError(INVALID_VALUE);
			else handle.setAuxiliarySend(value2, slot, filter);
			return;
		}
		if (!Std.isOfType(value1, Int))
		{
			setError(INVALID_VALUE);
			return;
		}
		source3f(source, param, value1, value2, value3);
		#end
	}

	public static function sourcefv(source:ALSource, param:Int, values:Array<Float>):Void
	{
		#if openfl_flight_native_host
		final count = sourceValueCount(param);
		if (!hasValues(values?.length, count)) return;
		if (count == 3) source3f(source, param, values[0], values[1], values[2]);
		else if (param == ORIENTATION) setSourceOrientation(source, values);
		else if (param == STEREO_ANGLES) setSourceStereoAngles(source, values[0], values[1]);
		else sourcef(source, param, values[0]);
		#end
	}

	public static function sourceiv(source:ALSource, param:Int, values:Array<Int>):Void
	{
		#if openfl_flight_native_host
		final count = sourceValueCount(param);
		if (!hasValues(values?.length, count)) return;
		if (param == AUXILIARY_SEND_FILTER)
		{
			source3i(source, param, values[0], values[1], values[2]);
			return;
		}
		if (count == 3) source3f(source, param, values[0], values[1], values[2]);
		else if (param == ORIENTATION) setSourceOrientation(source, [for (index in 0...count) values[index] * 1.0]);
		else if (param == STEREO_ANGLES)
		{
			if (requireSource(source) != null) setError(INVALID_ENUM);
		}
		else if (param == BUFFER)
		{
			final handle = requireSource(source);
			if (handle != null) attachBuffer(handle, ALC.current.device.buffers.get(values[0]), values[0] == 0);
		}
		else sourcei(source, param, values[0]);
		#end
	}

	public static function getSourcei(source:ALSource, param:Int):Dynamic
	{
		#if openfl_flight_native_host
		final handle = requireSource(source);
		if (handle == null) return 0;
		if (param == BUFFER) return handle.buffer == null ? null : new ALBuffer(handle.buffer);
		return Std.int(readScalar(handle, param));
		#else
		return 0;
		#end
	}

	/**
		An integer property of a source, without the box `getSourcei` gives it
		in, for the polling Lime's own sources do. Not for `AL.BUFFER`.
	**/
	@:noCompletion public static function __getSourceInt(source:ALSource, param:Int):Int
	{
		#if openfl_flight_native_host
		if (param == BUFFER) return 0;
		final handle = requireSource(source);
		return handle == null ? 0 : Std.int(readScalar(handle, param));
		#else
		return 0;
		#end
	}

	/**
		Reads double precision values of a source, from the `AL_SOFT_source_latency`
		extension of OpenAL Soft. `SEC_OFFSET_LATENCY_SOFT` gives the playback
		offset and the output's latency, in seconds. Without the extension, the
		values are 0.

		@param count	The number of values to read. By default, as many as
		`param` gives: 2 for `SEC_OFFSET_LATENCY_SOFT`, otherwise 1.
	**/
	public static function getSourcedvSOFT(source:ALSource, param:Int, ?count:Int):Array<Float>
	{
		if (count == null) count = (param == SEC_OFFSET_LATENCY_SOFT) ? 2 : 1;
		#if openfl_flight_native_host
		// lime-flight's OpenAL does not have AL_SOFT_source_latency, so, as Lime without it, the values are 0
		if (requireSource(source) == null) return [];
		#end
		return [for (i in 0...count) 0.0];
	}

	public static function getSourcef(source:ALSource, param:Int):Float
	{
		#if openfl_flight_native_host
		final handle = requireSource(source);
		return handle == null ? 0 : readScalar(handle, param);
		#else
		return 0;
		#end
	}

	public static function getSource3f(source:ALSource, param:Int):Array<Float>
	{
		#if openfl_flight_native_host
		final handle = requireSource(source);
		if (handle == null) return [0.0, 0.0, 0.0];
		return switch (param)
		{
			case POSITION: vectorValues(handle.position);
			case DIRECTION: vectorValues(handle.direction);
			case VELOCITY: vectorValues(handle.velocity);
			default:
				setError(INVALID_ENUM);
				[0.0, 0.0, 0.0];
		}
		#else
		return null;
		#end
	}

	public static function getSource3i(source:ALSource, param:Int):Array<Int>
	{
		final values = getSource3f(source, param);
		return values == null ? null : [for (value in values) Std.int(value)];
	}

	public static function getSourcefv(source:ALSource, param:Int, count:Int = 1):Array<Float>
	{
		#if openfl_flight_native_host
		return getSourceValues(source, param, count, false);
		#else
		return null;
		#end
	}

	public static function getSourceiv(source:ALSource, param:Int, count:Int = 1):Array<Int>
	{
		#if openfl_flight_native_host
		return [for (value in getSourceValues(source, param, count, true)) Std.int(value)];
		#else
		return null;
		#end
	}

	#if openfl_flight_native_host
	private static function setSourceStereoAngles(source:ALSource, left:Float, right:Float):Void
	{
		final handle = requireSource(source);
		if (handle == null) return;
		left = singlePrecision(left);
		right = singlePrecision(right);
		if (!Math.isFinite(left) || !Math.isFinite(right)) setError(INVALID_VALUE);
		else handle.setStereoAngles(left, right);
	}

	private static inline function singlePrecision(value:Float):Float return FPHelper.i32ToFloat(FPHelper.floatToI32(value));

	private static function setSourceOrientation(source:ALSource, values:Array<Float>):Void
	{
		final handle = requireSource(source);
		if (handle == null) return;
		for (index in 0...6)
		{
			if (!Math.isFinite(values[index]))
			{
				setError(INVALID_VALUE);
				return;
			}
		}
		handle.forward.setTo(values[0], values[1], values[2]);
		handle.up.setTo(values[3], values[4], values[5]);
		handle.updateSpatial();
	}

	private static inline function isNullHandle(value:Dynamic):Bool
		return value == null || (Std.isOfType(value, Int) && value == 0);

	private static function sourceValueCount(param:Int):Int
	{
		return switch (param)
		{
			case POSITION, VELOCITY, DIRECTION: 3;
			case ORIENTATION: 6;
			case STEREO_ANGLES: 2;
			case AUXILIARY_SEND_FILTER: 3;
			default: 1;
		}
	}

	private static function hasValues(length:Null<Int>, count:Int):Bool
	{
		if (length != null && length >= count) return true;
		setError(INVALID_VALUE);
		return false;
	}

	private static function getSourceValues(source:ALSource, param:Int, count:Int, integer:Bool):Array<Float>
	{
		if (count < 1)
		{
			setError(INVALID_VALUE);
			return [];
		}
		if (sourceValueCount(param) == 3) return copyValues(getSource3f(source, param), count);
		final handle = requireSource(source);
		if (handle == null) return copyValues([], count);
		if (param == ORIENTATION) return copyValues(vectorValues(handle.forward).concat(vectorValues(handle.up)), count);
		if (param == STEREO_ANGLES)
		{
			if (!integer) return copyValues([handle.stereoLeft, handle.stereoRight], count);
			setError(INVALID_ENUM);
			return copyValues([], count);
		}
		final value = integer && param == BUFFER ? (handle.buffer?.name ?? 0) : readScalar(handle, param);
		return copyValues([value], count);
	}

	private static function attachBuffer(source:Source, buffer:PCMBuffer, detach:Bool):Void
	{
		if (source.state == PLAYING || source.state == PAUSED) setError(INVALID_OPERATION);
		else if (buffer == null && !detach) setError(INVALID_VALUE);
		else source.attach(buffer);
	}

	private static function writeScalar(source:Source, param:Int, value:Float):Void
	{
		switch (param)
		{
			case DISTANCE_MODEL:
				final model = singlePrecision(value);
				if (!Math.isFinite(model) || model <= -1 || model >= EXPONENT_DISTANCE_CLAMPED + 1 || !validDistanceModel(Std.int(model)))
					setError(INVALID_VALUE);
				else
				{
					source.distanceModel = Std.int(model);
					source.updateSpatial();
				}
				return;
			case DIRECT_CHANNELS_SOFT:
				final mode = singlePrecision(value);
				if (!Math.isFinite(mode) || mode <= -1 || mode >= 3) setError(INVALID_VALUE);
				else
				{
					source.directChannels = Std.int(mode);
					source.updateSpatial();
				}
				return;
			case SOURCE_STATE, SOURCE_TYPE, BUFFERS_QUEUED, BUFFERS_PROCESSED:
				setError(INVALID_OPERATION);
				return;
			case LOOPING, SOURCE_RELATIVE:
				if (!Math.isFinite(value) || value <= -1 || value >= 2) setError(INVALID_VALUE);
				else if (param == LOOPING) source.looping = Std.int(value) == TRUE;
				else
				{
					source.relative = Std.int(value) == TRUE;
					source.updateSpatial();
				}
				return;
			case DIRECT_FILTER_GAINHF_AUTO
				, AUXILIARY_SEND_FILTER_GAIN_AUTO, AUXILIARY_SEND_FILTER_GAINHF_AUTO
				:
				if (!Math.isFinite(value) || value <= -1 || value >= 2)
				{
					setError(INVALID_VALUE);
					return;
				}
				final enabled = Std.int(value) == TRUE;
				switch (param)
				{
					case DIRECT_FILTER_GAINHF_AUTO: source.directGainHFAuto = enabled;
					case AUXILIARY_SEND_FILTER_GAIN_AUTO: source.auxiliaryGainAuto = enabled;
					case AUXILIARY_SEND_FILTER_GAINHF_AUTO: source.auxiliaryGainHFAuto = enabled;
				}
				source.updateSpatial();
				return;
			case BUFFER:
				setError(INVALID_ENUM);
				return;
			case GAIN, MIN_GAIN, MAX_GAIN:
				final gain = singlePrecision(value);
				if (gain >= 0)
				{
					switch (param)
					{
						case GAIN: source.gain = gain;
						case MIN_GAIN: source.minGain = gain;
						case MAX_GAIN: source.maxGain = gain;
					}
					source.updateSpatial();
				}
				else setError(INVALID_VALUE);
				return;
			default:
		}
		if (!Math.isFinite(value) || value < 0)
		{
			setError(INVALID_VALUE);
			return;
		}
		switch (param)
		{
			case PITCH if (value > 0): source.pitch = value;
			case REFERENCE_DISTANCE: source.referenceDistance = value;
			case MAX_DISTANCE: source.maxDistance = value;
			case ROLLOFF_FACTOR: source.rolloff = value;
			case CONE_INNER_ANGLE if (value <= 360): source.innerCone = value;
			case CONE_OUTER_ANGLE if (value <= 360): source.outerCone = value;
			case CONE_OUTER_GAIN if (value <= 1): source.outerGain = value;
			case AIR_ABSORPTION_FACTOR if (value <= 10): source.airAbsorption = value;
			case CONE_OUTER_GAINHF if (value <= 1): source.outerGainHF = value;
			case AIR_ABSORPTION_FACTOR, CONE_OUTER_GAINHF:
				setError(INVALID_VALUE);
				return;
			case SEC_OFFSET, SAMPLE_OFFSET, BYTE_OFFSET:
				final buffer = source.format;
				if (buffer == null)
				{
					setError(INVALID_VALUE);
					return;
				}
				final offset = switch (param)
				{
					case SEC_OFFSET: value * 1000;
					case SAMPLE_OFFSET: Math.floor(value) * 1000.0 / buffer.frequency;
					default: buffer.frameOffset(value) * 1000.0 / buffer.frequency;
				}
				if (!source.seek(offset)) setError(INVALID_VALUE);
				return;
			case PITCH, CONE_INNER_ANGLE, CONE_OUTER_ANGLE, CONE_OUTER_GAIN:
				setError(INVALID_VALUE);
				return;
			default:
				setError(INVALID_ENUM);
				return;
		}
		source.updateSpatial();
	}

	private static function readScalar(source:Source, param:Int):Float
	{
		return switch (param)
		{
			case LOOPING: source.looping ? TRUE : FALSE;
			case SOURCE_RELATIVE: source.relative ? TRUE : FALSE;
			case DIRECT_CHANNELS_SOFT: source.directChannels;
			case DISTANCE_MODEL: source.distanceModel;
			case SOURCE_STATE: source.state;
			case SOURCE_TYPE: source.type;
			case BUFFERS_QUEUED: source.queued;
			case BUFFERS_PROCESSED: source.processed;
			case PITCH: source.pitch;
			case GAIN: source.gain;
			case MIN_GAIN: source.minGain;
			case MAX_GAIN: source.maxGain;
			case REFERENCE_DISTANCE: source.referenceDistance;
			case MAX_DISTANCE: source.maxDistance;
			case ROLLOFF_FACTOR: source.rolloff;
			case CONE_INNER_ANGLE: source.innerCone;
			case CONE_OUTER_ANGLE: source.outerCone;
			case CONE_OUTER_GAIN: source.outerGain;
			case AIR_ABSORPTION_FACTOR: source.airAbsorption;
			case CONE_OUTER_GAINHF: source.outerGainHF;
			case DIRECT_FILTER_GAINHF_AUTO: source.directGainHFAuto ? TRUE : FALSE;
			case AUXILIARY_SEND_FILTER_GAIN_AUTO: source.auxiliaryGainAuto ? TRUE : FALSE;
			case AUXILIARY_SEND_FILTER_GAINHF_AUTO: source.auxiliaryGainHFAuto ? TRUE : FALSE;
			case SEC_OFFSET: source.currentTime / 1000;
			case SAMPLE_OFFSET, BYTE_OFFSET:
				final buffer = source.format;
				if (buffer == null) 0;
				else
				{
					final frame = Math.floor(source.currentTime * buffer.frequency / 1000 + 0.0000001);
					param == SAMPLE_OFFSET ? frame : buffer.byteOffset(frame);
				}
			default:
				setError(INVALID_ENUM);
				0;
		}
	}

	private static function findBuffer(buffer:ALBuffer):PCMBuffer
	{
		final value = Std.downcast((buffer : Dynamic), PCMBuffer);
		return value != null && ALC.current?.device.buffers.get(value.name) == value ? value : null;
	}

	private static function requireBuffer(buffer:ALBuffer):PCMBuffer
	{
		final handle = findBuffer(buffer);
		if (handle == null) setError(INVALID_NAME);
		return handle;
	}

	private static function findSource(source:ALSource):Source
	{
		final value = Std.downcast((source : Dynamic), Source);
		return value != null && ALC.current?.sources.exists(value) == true ? value : null;
	}

	private static function requireSource(source:ALSource):Source
	{
		final handle = findSource(source);
		if (handle == null) setError(INVALID_NAME);
		else handle.refresh();
		return handle;
	}

	private static function requireSources(sources:Array<ALSource>):Array<Source>
	{
		if (sources == null)
		{
			setError(INVALID_VALUE);
			return null;
		}
		final selected = new Array<Source>();
		for (source in sources)
		{
			final handle = requireSource(source);
			if (handle == null) return null;
			selected.push(handle);
		}
		return selected;
	}
	#end
}
#end
