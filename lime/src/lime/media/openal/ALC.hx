package lime.media.openal;

#if (!lime_doc_gen || lime_openal)
import lime.system.CFFIPointer.ManagedHandle;
import lime.media.openal._internal.Listener;
#if openfl_flight_desktop_audio_aux_echo
import lime._internal.flight.FlightDesktopAudioAuxiliarySlot;
import lime.media.openal._internal.AuxiliaryEffects.AuxiliarySlot;
#end
#if openfl_flight_desktop_audio_filtered_sends
import lime.media.openal._internal.Filter;
#end
#if openfl_flight_desktop_audio_samples
import lime.media.openal._internal.SourceObjects.PCMBuffer;
import lime.media.openal._internal.SourceObjects.Source;
#end
#if openfl_flight_desktop_audio
import lime._internal.flight.AudioDevice;
#end
#if (lime >= "8.4.0-rc.1")
import haxe.io.Bytes;
import lime.media.openal._internal.CaptureBackend;
#end

#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(lime._internal.backend.native.NativeCFFI)
class ALC
{
	public static inline var FALSE:Int = 0;
	public static inline var TRUE:Int = 1;
	public static inline var FREQUENCY:Int = 0x1007;
	public static inline var REFRESH:Int = 0x1008;
	public static inline var SYNC:Int = 0x1009;
	public static inline var MONO_SOURCES:Int = 0x1010;
	public static inline var STEREO_SOURCES:Int = 0x1011;
	public static inline var NO_ERROR:Int = 0;
	public static inline var INVALID_DEVICE:Int = 0xA001;
	public static inline var INVALID_CONTEXT:Int = 0xA002;
	public static inline var INVALID_ENUM:Int = 0xA003;
	public static inline var INVALID_VALUE:Int = 0xA004;
	public static inline var OUT_OF_MEMORY:Int = 0xA005;
	public static inline var ATTRIBUTES_SIZE:Int = 0x1002;
	public static inline var ALL_ATTRIBUTES:Int = 0x1003;
	public static inline var DEFAULT_DEVICE_SPECIFIER:Int = 0x1004;
	public static inline var DEVICE_SPECIFIER:Int = 0x1005;
	public static inline var EXTENSIONS:Int = 0x1006;
	public static inline var ENUMERATE_ALL_EXT:Int = 1;
	public static inline var DEFAULT_ALL_DEVICES_SPECIFIER:Int = 0x1012;
	public static inline var ALL_DEVICES_SPECIFIER:Int = 0x1013;
	#if (lime >= "8.4.0-rc.1")
	/**
		The name to read with `getStringList` for the names of the capture
		devices, when `device` is `null`, or with `getString` for an open capture
		device's name.
	**/
	public static inline var CAPTURE_DEVICE_SPECIFIER:Int = 0x310;
	/**
		The name to read with `getString` for the name of the default capture
		device, when `device` is `null`.
	**/
	public static inline var CAPTURE_DEFAULT_DEVICE_SPECIFIER:Int = 0x311;
	/**
		The name to read with `getIntegerv` for the number of sample frames a
		capture device holds, which is how many `captureSamples` can take.
	**/
	public static inline var CAPTURE_SAMPLES:Int = 0x312;
	/**
		The name to read with `getIntegerv` for whether a device is still
		connected: `TRUE`, or `FALSE` once it has been unplugged or lost. It needs
		the `ALC_EXT_disconnect` extension, which `isExtensionPresent` checks for.
	**/
	public static inline var CONNECTED:Int = 0x313;
	/**
		The device type of playback devices, for `eventIsSupported`, from the
		`ALC_SOFT_system_events` extension of OpenAL Soft.
	**/
	public static inline var PLAYBACK_DEVICE_SOFT:Int = 0x19D4;
	/**
		The device type of capture devices, for `eventIsSupported`, from the
		`ALC_SOFT_system_events` extension of OpenAL Soft.
	**/
	public static inline var CAPTURE_DEVICE_SOFT:Int = 0x19D5;
	/**
		The event type of the system's default device changing, for
		`eventIsSupported`.
	**/
	public static inline var EVENT_TYPE_DEFAULT_DEVICE_CHANGED_SOFT:Int = 0x19D6;
	/**
		The event type of a device being added to the system, for
		`eventIsSupported`.
	**/
	public static inline var EVENT_TYPE_DEVICE_ADDED_SOFT:Int = 0x19D7;
	/**
		The event type of a device being removed from the system, for
		`eventIsSupported`.
	**/
	public static inline var EVENT_TYPE_DEVICE_REMOVED_SOFT:Int = 0x19D8;
	/**
		What `eventIsSupported` returns when OpenAL can report the event.
	**/
	public static inline var EVENT_SUPPORTED_SOFT:Int = 0x19D9;
	/**
		What `eventIsSupported` returns when OpenAL can't report the event, or
		doesn't have the `ALC_SOFT_system_events` extension.
	**/
	public static inline var EVENT_NOT_SUPPORTED_SOFT:Int = 0x19DA;
	#end

	private static inline final DEVICE_NAME = "Flight";
	private static inline final MAJOR_VERSION = 0x1000;
	private static inline final MINOR_VERSION = 0x1001;
	private static inline final ENUMERATION_EXTENSIONS = "ALC_ENUMERATE_ALL_EXT ALC_ENUMERATION_EXT";
	#if openfl_flight_desktop_audio_aux_echo
	private static inline final EFX_MAJOR_VERSION = 0x20001;
	private static inline final EFX_MINOR_VERSION = 0x20002;
	private static inline final MAX_AUXILIARY_SENDS = 0x20003;
	private static inline final AUXILIARY_SEND_LIMIT = #if openfl_flight_desktop_audio_filtered_sends 16 #else 2 #end;
	#end
	@:allow(lime.media.openal.AL)
	private static var current:ContextHandle;
	private static var globalError:Int = NO_ERROR;
	#if openfl_flight_desktop_audio
	private static var devices:Array<DeviceHandle> = [];
	#end

	public static function closeDevice(device:ALDevice):Bool
	{
		final handle = deviceHandle(device);
		if (handle == null) return false;
		if (current != null && current.device == handle) current = null;
		handle.close();
		#if openfl_flight_desktop_audio
		devices.remove(handle);
		updateOutput();
		#end
		return true;
	}

	public static function createContext(device:ALDevice, attrlist:Array<Int> = null):ALContext
	{
		final handle = deviceHandle(device);
		if (handle == null) return null;

		var monoSources = handle.monoSources;
		var stereoSources = handle.stereoSources;
		#if openfl_flight_desktop_audio_aux_echo
		var auxiliarySends = handle.auxiliarySends;
		#end
		if (attrlist != null)
		{
			var i = 0;
			while (i < attrlist.length && attrlist[i] != 0)
			{
				final parameter = attrlist[i++];
				if (i == attrlist.length || attrlist[i] < 0)
				{
					setError(INVALID_VALUE, handle);
					return null;
				}
				final value = attrlist[i++];
				switch (parameter)
				{
					case MONO_SOURCES: monoSources = value;
					case STEREO_SOURCES: stereoSources = value;
					#if openfl_flight_desktop_audio_aux_echo
					case MAX_AUXILIARY_SENDS: auxiliarySends = value < AUXILIARY_SEND_LIMIT ? value : AUXILIARY_SEND_LIMIT;
					#end
					case FREQUENCY, REFRESH, SYNC:
						// The shared output retains its negotiated timing.
					default:
						setError(INVALID_ENUM, handle);
						return null;
				}
			}
		}
		handle.monoSources = monoSources;
		handle.stereoSources = stereoSources;
		#if openfl_flight_desktop_audio_aux_echo
		if (auxiliarySends < handle.auxiliarySends)
		{
			for (context in handle.contexts)
				for (source in context.sources.keys()) source.limitAuxiliarySends(auxiliarySends);
		}
		handle.auxiliarySends = auxiliarySends;
		#end
		final context = new ContextHandle(handle);
		handle.contexts.push(context);
		return new ALContext(context);
	}

	public static function destroyContext(context:ALContext):Void
	{
		final handle = contextHandle(context);
		if (handle == null) return;
		if (current == handle)
		{
			setError(INVALID_CONTEXT, handle.device);
			return;
		}
		handle.device.contexts.remove(handle);
		handle.close();
	}

	#if (lime >= "8.4.0-rc.1")
	/**
		Returns `EVENT_SUPPORTED_SOFT` if OpenAL can report `eventType`, one of the
		`EVENT_TYPE_*_SOFT` values, for `deviceType`, which is `PLAYBACK_DEVICE_SOFT`
		or `CAPTURE_DEVICE_SOFT`, on this system. Returns `EVENT_NOT_SUPPORTED_SOFT`
		otherwise, and without the `ALC_SOFT_system_events` extension of OpenAL Soft.
	**/
	public static function eventIsSupported(eventType:Int, deviceType:Int):Int
	{
		// Flight's playback devices and the capture devices report no system events (no ALC_SOFT_system_events)
		return EVENT_NOT_SUPPORTED_SOFT;
	}
	#end

	public static function getContextsDevice(context:ALContext):ALDevice
	{
		final handle = contextHandle(context);
		return handle == null ? null : new ALDevice(handle.device);
	}

	public static function getCurrentContext():ALContext
	{
		return current == null ? null : new ALContext(current);
	}

	#if openfl_flight_desktop_audio
	@:allow(lime.media.AudioManager)
	private static function playbackListener():Listener
	{
		return current?.listener;
	}
	#end

	public static function getError(device:ALDevice):Int
	{
		#if (lime >= "8.4.0-rc.1")
		final capture = Std.downcast((device : Dynamic), CaptureHandle);
		if (capture != null)
		{
			// An error of Lime's own, from a call it refused before OpenAL saw it
			final native = capture.closed ? NO_ERROR : capture.device.getError();
			final held = capture.error;
			capture.error = NO_ERROR;
			return held != NO_ERROR ? held : native;
		}
		#end
		final handle = Std.downcast((device : Dynamic), DeviceHandle);
		if (handle == null)
		{
			final error = globalError;
			globalError = NO_ERROR;
			return error;
		}
		final error = handle.error;
		handle.error = NO_ERROR;
		return error;
	}

	public static function getErrorString(device:ALDevice):String
	{
		return switch (getError(device))
		{
			case INVALID_DEVICE: "INVALID_DEVICE: Invalid device (or no device?)";
			case INVALID_CONTEXT: "INVALID_CONTEXT: Invalid context (or no context?)";
			case INVALID_ENUM: "INVALID_ENUM: Invalid enum value";
			case INVALID_VALUE: "INVALID_VALUE: Invalid param value";
			case OUT_OF_MEMORY: "OUT_OF_MEMORY: OpenAL has run out of memory";
			default: "";
		}
	}

	public static function getIntegerv(device:ALDevice, param:Int, size:Int):Array<Int>
	{
		#if (lime >= "8.4.0-rc.1")
		final capture = Std.downcast((device : Dynamic), CaptureHandle);
		if (capture != null)
		{
			if (capture.closed) return [];
			if (size <= 0)
			{
				capture.error = INVALID_VALUE;
				return [];
			}
			return [capture.device.getInteger(param)];
		}
		#end
		#if openfl_flight_desktop_audio
		final handle = (device : Dynamic) == null ? null : deviceHandle(device);
		if ((device : Dynamic) != null && handle == null) return [];
		if (size <= 0)
		{
			setError(INVALID_VALUE, handle);
			return [];
		}
		if (param == MAJOR_VERSION || param == MINOR_VERSION) return [1];
		if (handle == null)
		{
			setError(switch (param)
			{
				case ATTRIBUTES_SIZE, ALL_ATTRIBUTES, FREQUENCY, REFRESH, SYNC, MONO_SOURCES, STEREO_SOURCES: INVALID_DEVICE;
				default: INVALID_ENUM;
			});
			return [];
		}
		final values = switch (param)
		{
			case FREQUENCY: [AudioDevice.SAMPLE_RATE];
			case REFRESH: [handle.refresh];
			case SYNC: [FALSE];
			case MONO_SOURCES: [handle.monoSources];
			case STEREO_SOURCES: [handle.stereoSources];
			#if openfl_flight_desktop_audio_aux_echo
			case EFX_MAJOR_VERSION: [1];
			case EFX_MINOR_VERSION: [0];
			case MAX_AUXILIARY_SENDS: [handle.auxiliarySends];
			#end
			case ATTRIBUTES_SIZE: [deviceAttributes(handle).length];
			case ALL_ATTRIBUTES: deviceAttributes(handle);
			default:
				setError(INVALID_ENUM, handle);
				return [];
		};
		if (size < values.length)
		{
			setError(INVALID_VALUE, handle);
			return [];
		}
		return values;
		#else
		return null;
		#end
	}

	#if openfl_flight_desktop_audio
	private static function deviceAttributes(handle:DeviceHandle):Array<Int>
	{
		return [
			MAJOR_VERSION, 1, MINOR_VERSION, 1,
			#if openfl_flight_desktop_audio_aux_echo
			EFX_MAJOR_VERSION, 1, EFX_MINOR_VERSION, 0,
			#end
			FREQUENCY, AudioDevice.SAMPLE_RATE, REFRESH, handle.refresh, SYNC, FALSE,
			MONO_SOURCES, handle.monoSources, STEREO_SOURCES, handle.stereoSources,
			#if openfl_flight_desktop_audio_aux_echo
			MAX_AUXILIARY_SENDS, handle.auxiliarySends,
			#end
			0
		];
	}
	#end

	public static function getString(device:ALDevice, param:Int):String
	{
		#if (lime >= "8.4.0-rc.1")
		final capture = Std.downcast((device : Dynamic), CaptureHandle);
		if (capture != null) return capture.closed ? null : capture.device.getString(param);
		if ((device : Dynamic) == null && (param == CAPTURE_DEVICE_SPECIFIER || param == CAPTURE_DEFAULT_DEVICE_SPECIFIER))
		{
			final backend = __sharedCaptureBackend();
			final names = backend == null ? null : backend.strings(param);
			return names == null || names.length == 0 ? null : names[0];
		}
		#end
		#if openfl_flight_desktop_audio
		final handle = (device : Dynamic) == null ? null : deviceHandle(device);
		if ((device : Dynamic) != null && handle == null) return null;
		return switch (param)
		{
			case DEFAULT_DEVICE_SPECIFIER, DEFAULT_ALL_DEVICES_SPECIFIER, DEVICE_SPECIFIER, ALL_DEVICES_SPECIFIER: DEVICE_NAME;
			case EXTENSIONS if (handle == null): ENUMERATION_EXTENSIONS;
			case EXTENSIONS: ENUMERATION_EXTENSIONS #if openfl_flight_desktop_audio_aux_echo + " ALC_EXT_EFX" #end
				#if openfl_flight_desktop_audio_suspend + " ALC_SOFT_pause_device" #end;
			case NO_ERROR: "No Error";
			case INVALID_DEVICE: "Invalid Device";
			case INVALID_CONTEXT: "Invalid Context";
			case INVALID_ENUM: "Invalid Enum";
			case INVALID_VALUE: "Invalid Value";
			case OUT_OF_MEMORY: "Out of Memory";
			default:
				setError(INVALID_ENUM, handle);
				null;
		}
		#else
		return null;
		#end
	}

	#if (lime >= "8.4.0-rc.1")
	/**
		Returns the strings OpenAL gives for `param`, one for each device when `device`
		is `null` and `param` is `DEVICE_SPECIFIER`, `CAPTURE_DEVICE_SPECIFIER` or
		`ALL_DEVICES_SPECIFIER`. `getString()` returns only the first of those.
	**/
	public static function getStringList(device:ALDevice, param:Int):Array<String>
	{
		if ((device : Dynamic) == null && param == CAPTURE_DEVICE_SPECIFIER)
		{
			final backend = __captureBackend();
			return (backend == null ? null : backend.strings(param)) ?? [];
		}
		final value = getString(device, param);
		return value == null ? [] : [value];
	}

	/**
		Returns whether `device`, or OpenAL itself when `device` is `null`, has the
		ALC extension named `extname`, such as `ALC_EXT_disconnect`. It returns
		`false` where Lime doesn't use OpenAL Soft: on iOS, tvOS and the web, and
		with MojoAL.
	**/
	public static function isExtensionPresent(device:ALDevice, extname:String):Bool
	{
		if (extname == null)
		{
			return false;
		}

		final capture = Std.downcast((device : Dynamic), CaptureHandle);
		if (capture != null) return !capture.closed && capture.device.isExtensionPresent(extname);
		final backend = (device : Dynamic) == null ? __sharedCaptureBackend() : null;
		if (backend != null && backend.isExtensionPresent(extname)) return true;

		// Flight's playback devices, which name their extensions as getString does
		final extensions = getString(device, EXTENSIONS);
		if (extensions == null) return false;
		final wanted = extname.toUpperCase();
		for (name in extensions.split(" ")) if (name.toUpperCase() == wanted) return true;
		return false;
	}

	/**
		Opens a capture device, such as a microphone, to record from. `AudioInput`
		records from one without these calls.

		@param deviceName The device's name, from `getStringList` with
		`CAPTURE_DEVICE_SPECIFIER`, or `null` for the default device.
		@param frequency The sample rate to record at, in Hz.
		@param format The sample format, such as `AL.FORMAT_MONO16`.
		@param bufferSize How many sample frames the device can hold until
		`captureSamples` takes them.
		@return The device, or `null` if it can't be opened or there is no OpenAL.
	**/
	public static function captureOpenDevice(deviceName:String = null, frequency:Int, format:Int, bufferSize:Int):ALDevice
	{
		// The size of its frames, which captureSamples checks a buffer against. A format Lime doesn't know is
		// kept as 0, so every call to read from the device is refused, as stock refuses it (#2748)
		return __captureOpen(deviceName, frequency, format, bufferSize, __captureFrameSize(format));
	}

	// Opens a capture device whose frames are `frameSize` bytes; 0 for a device whose format Lime never learned
	@:noCompletion private static function __captureOpen(deviceName:String, frequency:Int, format:Int, bufferSize:Int, frameSize:Int):ALDevice
	{
		final backend = __captureBackend();
		final device = backend == null ? null : backend.open(deviceName, frequency, format, bufferSize);
		return device == null ? null : new ALDevice(new CaptureHandle(device, frameSize));
	}

	/**
		Closes a capture device that `captureOpenDevice` opened, and returns
		whether it was closed. It returns `false` where there is no OpenAL.
	**/
	public static function captureCloseDevice(device:ALDevice):Bool
	{
		final capture = Std.downcast((device : Dynamic), CaptureHandle);
		if (capture == null || capture.closed) return false;
		final closed = capture.device.close();
		if (closed) capture.closed = true;
		return closed;
	}

	/**
		Starts recording into the capture device's buffer.
	**/
	public static function captureStart(device:ALDevice):Void
	{
		final capture = Std.downcast((device : Dynamic), CaptureHandle);
		if (capture != null && !capture.closed) capture.device.start();
	}

	/**
		Stops recording. The sample frames already recorded stay for
		`captureSamples` to take.
	**/
	public static function captureStop(device:ALDevice):Void
	{
		final capture = Std.downcast((device : Dynamic), CaptureHandle);
		if (capture != null && !capture.closed) capture.device.stop();
	}

	/**
		Moves `samples` sample frames that the capture device has recorded into
		`buffer`, the oldest first. Read `CAPTURE_SAMPLES` with `getIntegerv` to
		know how many there are: asking for more copies nothing.

		A call is refused where `buffer` can't hold `samples` frames of the
		format the device was opened with, or is `null`, or `samples` is
		negative, and so is any call for a device that `captureOpenDevice` didn't
		open, whose format Lime doesn't know. A refused call takes nothing from
		the device and writes nothing, and `getError` then gives
		`INVALID_VALUE`.
	**/
	public static function captureSamples(device:ALDevice, buffer:Bytes, samples:Int):Void
	{
		final capture = Std.downcast((device : Dynamic), CaptureHandle);
		// The buffer's frames are counted by division, as a count of frames whose size in bytes wraps in 32 bits
		// would pass a check by multiplication, and OpenAL wrote past the end of a buffer too short (#2748)
		final frameSize = capture == null || capture.closed ? 0 : capture.frameSize;
		if (buffer == null || samples < 0 || frameSize == 0 || Std.int(buffer.length / frameSize) < samples)
		{
			if (capture != null) capture.error = INVALID_VALUE;
			else setError(INVALID_VALUE);
			return;
		}

		capture.device.samples(buffer, samples);
	}

	// The capture backend, which only ALC's capture calls name, so that an application that never captures keeps
	// no reference to OpenAL Soft once dead code is removed (CaptureBackend)
	@:noCompletion private static var __capture:CaptureBackend;

	// Found by name, as only an application that captures has it: lime._internal.macros.CaptureMacro adds it where
	// the application uses AudioInput or one of these capture calls
	@:noCompletion private static function __captureBackend():CaptureBackend
	{
		if (__capture == null)
		{
			final type = Type.resolveClass("lime.media.openal._internal.NativeCapture");
			if (type != null) __capture = Type.createInstance(type, []);
		}
		return __capture;
	}

	@:noCompletion private static inline function __sharedCaptureBackend():CaptureBackend
	{
		return __captureBackend();
	}

	// The size of a frame of each format OpenAL Soft captures in, 0 for one it doesn't: its channels times the size of
	// a sample, a byte for the 8-bit formats, two for the 16-bit and four for the 32-bit integer and float ones
	@:noCompletion private static function __captureFrameSize(format:Int):Int
	{
		var channels = switch (format)
		{
			// MONO8, MONO16, MONO_I32, MONO_FLOAT32
			case 0x1100, 0x1101, 0x19DB, 0x10010: 1;
			// STEREO8, STEREO16, STEREO_I32, STEREO_FLOAT32
			case 0x1102, 0x1103, 0x19DC, 0x10011: 2;
			// QUAD8, QUAD16, QUAD32, QUAD_I32, QUAD_FLOAT32
			case 0x1204, 0x1205, 0x1206, 0x19DF, 0x19E0: 4;
			// 51CHN8, 51CHN16, 51CHN32, 51CHN_I32, 51CHN_FLOAT32
			case 0x120A, 0x120B, 0x120C, 0x19E1, 0x19E2: 6;
			// 61CHN8, 61CHN16, 61CHN32, 61CHN_I32, 61CHN_FLOAT32
			case 0x120D, 0x120E, 0x120F, 0x19E3, 0x19E4: 7;
			// 71CHN8, 71CHN16, 71CHN32, 71CHN_I32, 71CHN_FLOAT32
			case 0x1210, 0x1211, 0x1212, 0x19E5, 0x19E6: 8;
			default: 0;
		}

		var sampleSize = switch (format)
		{
			case 0x1100, 0x1102, 0x1204, 0x120A, 0x120D, 0x1210: 1;
			case 0x1101, 0x1103, 0x1205, 0x120B, 0x120E, 0x1211: 2;
			default: 4;
		}

		return channels * sampleSize;
	}
	#end

	public static function makeContextCurrent(context:ALContext):Bool
	{
		#if openfl_flight_desktop_audio
		if ((context : Dynamic) == null)
		{
			current = null;
			return true;
		}
		final handle = contextHandle(context);
		if (handle == null) return false;
		current = handle;
		return true;
		#else
		return false;
		#end
	}

	public static function openDevice(deviceName:String = null):ALDevice
	{
		#if openfl_flight_desktop_audio
		final output = AudioDevice.desktop;
		if (output == null)
		{
			setError(INVALID_DEVICE);
			return null;
		}
		if (deviceName != null && deviceName != "" && deviceName != DEVICE_NAME)
		{
			setError(INVALID_VALUE);
			return null;
		}
		if (devices.length == 0) releaseOutput = output.closing.subscribe(_ -> closeOutput());
		final handle = new DeviceHandle();
		devices.push(handle);
		updateOutput();
		return new ALDevice(handle);
		#else
		return null;
		#end
	}

	public static function pauseDevice(device:ALDevice):Void
	{
		final handle = deviceHandle(device);
		if (handle == null) return;
		if (handle.paused) return;
		handle.paused = true;
		#if openfl_flight_desktop_audio
		updateOutput();
		#end
		#if openfl_flight_desktop_audio_samples
		for (context in handle.contexts)
			for (source in context.sources.keys()) source.setDevicePaused(true);
		#end
	}

	public static function processContext(context:ALContext):Void
	{
		final handle = contextHandle(context);
		if (handle == null || !handle.listener.suspended) return;
		handle.listener.suspended = false;
		handle.updateSpatial();
	}

	#if (lime >= "8.4.0-rc.1")
	/**
		Moves the playback `device` to the output named `deviceName`, or to the
		default output when `deviceName` is `null`, keeping its contexts, sources and
		buffers. Sources that were playing carry on from where they were.

		`attributes` are the same as for `createContext()`, ending with `0`, or
		`null` for the defaults. Needs the `ALC_SOFT_reopen_device` extension of
		OpenAL Soft. Returns `false` if the output could not be opened, and the
		device then keeps the output it had.
	**/
	public static function reopenDevice(device:ALDevice, deviceName:String = null, attributes:Array<Int> = null):Bool
	{
		// Flight's playback devices have no ALC_SOFT_reopen_device, so a device keeps its output, as without it
		return false;
	}
	#end

	public static function resumeDevice(device:ALDevice):Void
	{
		final handle = deviceHandle(device);
		if (handle == null) return;
		if (!handle.paused) return;
		handle.paused = false;
		#if openfl_flight_desktop_audio_samples
		for (context in handle.contexts)
			for (source in context.sources.keys()) source.setDevicePaused(false);
		#end
		#if openfl_flight_desktop_audio
		updateOutput();
		#end
	}

	public static function suspendContext(context:ALContext):Void
	{
		final handle = contextHandle(context);
		if (handle != null) handle.listener.suspended = true;
	}

	private static function deviceHandle(device:ALDevice):DeviceHandle
	{
		final handle = Std.downcast((device : Dynamic), DeviceHandle);
		if (handle != null && !handle.closed) return handle;
		#if openfl_flight_desktop_audio
		setError(INVALID_DEVICE);
		#end
		return null;
	}

	private static function contextHandle(context:ALContext):ContextHandle
	{
		final handle = Std.downcast((context : Dynamic), ContextHandle);
		if (handle != null && !handle.closed && !handle.device.closed) return handle;
		#if openfl_flight_desktop_audio
		setError(INVALID_CONTEXT);
		#end
		return null;
	}

	private static function setError(error:Int, ?device:DeviceHandle):Void
	{
		if (device == null)
		{
			if (globalError == NO_ERROR) globalError = error;
		}
		else if (device.error == NO_ERROR) device.error = error;
	}

	#if openfl_flight_desktop_audio
	private static var releaseOutput:Void->Void;
	#if openfl_flight_desktop_audio_suspend
	private static var outputPaused = false;
	#end

	private static function updateOutput():Void
	{
		#if openfl_flight_desktop_audio_suspend
		final paused = devices.length > 0 && Lambda.foreach(devices, device -> device.paused);
		if (paused != outputPaused && AudioDevice.desktop?.setSuspended(paused) == true) outputPaused = paused;
		#end
		if (devices.length == 0 && releaseOutput != null)
		{
			releaseOutput();
			releaseOutput = null;
		}
	}

	private static function closeOutput():Void
	{
		for (device in devices) device.close();
		devices.resize(0);
		current = null;
		releaseOutput = null;
		#if openfl_flight_desktop_audio_suspend
		outputPaused = false;
		#end
	}
	#end
}

#if (lime >= "8.4.0-rc.1")
// A capture device, OpenAL Soft's own as stock records with it (CaptureBackend); playback devices are Flight's
private class CaptureHandle extends ManagedHandle
{
	public final device:CaptureDevice;
	public final frameSize:Int;
	public var error = 0;
	public var closed = false;

	public function new(device:CaptureDevice, frameSize:Int)
	{
		super();
		this.device = device;
		this.frameSize = frameSize;
	}
}
#end

private class DeviceHandle extends ManagedHandle
{
	public final contexts:Array<ContextHandle> = [];
	#if openfl_flight_desktop_audio_aux_echo
	public final effectOwner = new ManagedHandle();
	public var auxiliarySends = 2;
	#end
	#if openfl_flight_desktop_audio_direct_filter
	public final filterOwner = new ManagedHandle();
	#end
	#if openfl_flight_desktop_audio_filtered_sends
	public final filters:Map<Int, Filter> = [];
	private var nextFilterName = 1;

	public function createNamedFilter():Filter
	{
		if (nextFilterName <= 0) return null;
		final filter = new Filter(filterOwner, nextFilterName);
		nextFilterName = nextFilterName == 0x7fffffff ? 0 : nextFilterName + 1;
		filters.set(filter.name, filter);
		return filter;
	}
	#end
	#if openfl_flight_desktop_audio_samples
	public final buffers:Map<Int, PCMBuffer> = [];
	private var nextBufferName = 1;

	public function createBuffer():PCMBuffer
	{
		var name:Int;
		do
		{
			name = nextBufferName;
			nextBufferName = name == 0x7fffffff ? 1 : name + 1;
		}
		while (buffers.exists(name));
		final buffer = new PCMBuffer(name);
		buffers.set(name, buffer);
		return buffer;
	}
	#end
	public final refresh = 50;
	public var monoSources = 255;
	public var stereoSources = 1;
	public var error = ALC.NO_ERROR;
	public var closed = false;
	public var paused = false;

	public function close():Void
	{
		closed = true;
		for (context in contexts) context.close();
		contexts.resize(0);
		#if openfl_flight_desktop_audio_filtered_sends
		filters.clear();
		#end
		#if openfl_flight_desktop_audio_samples
		for (buffer in buffers) buffer.bytes = null;
		buffers.clear();
		#end
	}
}

private class ContextHandle extends ManagedHandle
{
	public final device:DeviceHandle;
	public final listener = new Listener();
	#if openfl_flight_desktop_audio_aux_echo
	public final auxiliarySlots:Map<Int, AuxiliarySlot> = [];
	private var nextAuxiliarySlotName = 1;

	public function createAuxiliarySlot(nativeSlot:FlightDesktopAudioAuxiliarySlot):AuxiliarySlot
	{
		if (nextAuxiliarySlotName <= 0) return null;
		final slot = new AuxiliarySlot(nextAuxiliarySlotName, nativeSlot, listener);
		nextAuxiliarySlotName = nextAuxiliarySlotName == 0x7fffffff ? 0 : nextAuxiliarySlotName + 1;
		auxiliarySlots.set(slot.name, slot);
		return slot;
	}
	#end
	#if openfl_flight_desktop_audio_samples
	public final sources:Map<Source, Bool> = [];
	#end
	public var closed = false;
	public var alError:Int = 0;

	public function new(device:DeviceHandle)
	{
		super();
		this.device = device;
		#if openfl_flight_desktop_audio_samples
		listener.changed.subscribe(_ -> {
			for (source in sources.keys()) source.updateSpatial();
		});
		#end
	}

	public function close():Void
	{
		closed = true;
		#if openfl_flight_desktop_audio_samples
		for (source in sources.keys()) source.dispose();
		sources.clear();
		#end
		#if openfl_flight_desktop_audio_aux_echo
		for (slot in auxiliarySlots) slot.nativeSlot.close();
		auxiliarySlots.clear();
		#end
		listener.close();
	}

	public function updateSpatial():Void
	{
		listener.updateSpatial();
		#if openfl_flight_desktop_audio_aux_echo
		for (slot in auxiliarySlots) slot.update();
		#end
	}
}
#end
