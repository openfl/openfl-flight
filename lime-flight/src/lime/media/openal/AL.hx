package lime.media.openal;

#if (!lime_doc_gen || lime_openal)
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
		#if openfl_flight_desktop_audio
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
		#if openfl_flight_desktop_audio
		final context = ALC.current;
		if (context == null) return [];
		if (count < 1)
		{
			setError(INVALID_VALUE);
			return [];
		}
		final value = switch (param)
		{
			case DOPPLER_FACTOR, DOPPLER_VELOCITY: 1;
			case SPEED_OF_SOUND: 343;
			case DISTANCE_MODEL: INVERSE_DISTANCE_CLAMPED;
			default:
				setError(INVALID_ENUM);
				0;
		};
		final result = [value];
		for (_ in 1...count) result.push(0);
		return result;
		#else
		return null;
		#end
	}

	public static function getString(param:Int):String
	{
		#if openfl_flight_desktop_audio
		return switch (param)
		{
			case NO_ERROR: "No Error";
			case INVALID_NAME: "Invalid Name";
			case INVALID_ENUM: "Invalid Enum";
			case INVALID_VALUE: "Invalid Value";
			case INVALID_OPERATION: "Invalid Operation";
			case OUT_OF_MEMORY: "Out of Memory";
			case VENDOR if (ALC.current != null): "Flight";
			case VERSION if (ALC.current != null): "1.1";
			case RENDERER if (ALC.current != null): "Flight shared audio mixer";
			case EXTENSIONS if (ALC.current != null): "";
			default:
				setError(INVALID_ENUM);
				null;
		}
		#else
		return null;
		#end
	}

	#if openfl_flight_desktop_audio
	private static function setError(error:Int):Void
	{
		final context = ALC.current;
		if (context != null && context.alError == NO_ERROR) context.alError = error;
	}
	#end
}
#end
