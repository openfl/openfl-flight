package lime.net.curl;

#if (!lime_doc_gen || lime_curl)
import lime.system.CFFIPointer;
#if (lime_cffi && lime_curl && (hl || cpp) && !macro)
import lime._internal.flight.CurlNative;
import lime._internal.flight.CurlNative.CurlNativeMulti;
import haxe.io.Bytes;
import lime.system.CFFIPointer.ManagedHandle;
#end

#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
class CURL
{
	public static inline var GLOBAL_SSL:Int = 1 << 0;
	public static inline var GLOBAL_WIN32:Int = 1 << 1;
	public static inline var GLOBAL_ALL:Int = GLOBAL_SSL | GLOBAL_WIN32;
	public static inline var GLOBAL_NOTHING:Int = 0;
	public static inline var GLOBAL_DEFAULT:Int = GLOBAL_ALL;
	public static inline var GLOBAL_ACK_EINTR:Int = 1 << 2;

	@:noCompletion private final handle:CFFIPointer;
	#if (lime_cffi && lime_curl && (hl || cpp) && !macro)
	@:noCompletion private final state:CurlState;
	#end

	public function new(handle:CFFIPointer = null)
	{
		#if (lime_cffi && lime_curl && (hl || cpp) && !macro)
		final source:Dynamic = handle;
		state = source == null ? new CurlState(new CurlNative()) : Std.downcast(source, CurlState);
		this.handle = state == null ? handle : new CFFIPointer(state);
		#else
		this.handle = handle;
		#end
	}

	public function cleanup():Void
	{
		#if (lime_cffi && lime_curl && (hl || cpp) && !macro)
		if (state == null) return;
		if (state.owner != null) state.owner.removeHandle(this);
		state.native.close();
		state.clearCallbacks();
		#end
	}

	public function clone():CURL
	{
		#if (lime_cffi && lime_curl && (hl || cpp) && !macro)
		final copy = state?.native.clone();
		if (copy != null)
		{
			final cloned = new CurlState(copy);
			cloned.header = state.header;
			cloned.write = state.write;
			cloned.progress = state.progress;
			cloned.transfer = state.transfer;
			return new CURL(new CFFIPointer(cloned));
		}
		#end
		return null;
	}

	public function escape(url:String, length:Int):String
	{
		return #if (lime_cffi && lime_curl && (hl || cpp) && !macro) state?.native.escape(url, length, false) #else null #end;
	}

	public static function getDate(date:String, now:Int):Int
	{
		return #if (lime_cffi && lime_curl && (hl || cpp) && !macro) Std.int(CurlNative.date(date, now)) #else 0 #end;
	}

	public function getInfo(info:CURLInfo):Dynamic
	{
		#if (lime_cffi && lime_curl && (hl || cpp) && !macro)
		if (state == null || !state.native.available()) return null;
		return switch ((info:Int) & 0xF00000)
		{
			case 0x100000: state.native.infoString(info);
			case 0x200000 | 0x600000: Std.int(state.native.infoNumber(info));
			case 0x300000: state.native.infoNumber(info);
			case 0x400000 if (info == COOKIELIST): state.native.infoList(info);
			default: null;
		};
		#else
		return null;
		#end
	}

	public static function globalCleanup():Void
	{
		#if (lime_cffi && lime_curl && (hl || cpp) && !macro) CurlNative.cleanup(); #end
	}

	public static function globalInit(flags:Int):CURLCode
	{
		return cast #if (lime_cffi && lime_curl && (hl || cpp) && !macro) CurlNative.init(flags) #else 0 #end;
	}

	public function pause(bitMask:Int):CURLCode
	{
		return #if (lime_cffi && lime_curl && (hl || cpp) && !macro) state == null ? FAILED_INIT : cast state.native.pause(bitMask) #else cast 0 #end;
	}

	public function perform():CURLCode
	{
		#if (lime_cffi && lime_curl && (hl || cpp) && !macro)
		if (state == null) return FAILED_INIT;
		return cast state.perform();
		#else
		return cast 0;
		#end
	}

	public function reset():Void
	{
		#if (lime_cffi && lime_curl && (hl || cpp) && !macro)
		if (state == null) return;
		state.native.reset();
		state.clearCallbacks();
		#end
	}

	public function setOption(option:CURLOption, parameter:Dynamic):CURLCode
	{
		#if (lime_cffi && lime_curl && (hl || cpp) && !macro)
		if (state == null || !state.native.available()) return FAILED_INIT;
		return switch (option)
		{
			case HEADERFUNCTION | WRITEFUNCTION | PROGRESSFUNCTION | XFERINFOFUNCTION:
				setCallback(option, parameter);
			case READFUNCTION:
				// Lime supplies the upload callback internally for READDATA.
				OK;
			case ERRORBUFFER:
				// As Lime 8.4: any value but false or null turns the handle's error buffer on, for getErrorBuffer.
				// The buffer is the handle's own, never the caller's value.
				// The test is by type: hxcpp compares a Dynamic string with false by its value, so "xxxx" equalled it.
				cast state.native.setErrorBuffer(parameter != null && !(Std.isOfType(parameter, Bool) && !(parameter : Bool)));
			case READDATA:
				parameter == null || Std.isOfType(parameter, Bytes) ? cast state.native.setBytes(option, parameter) : BAD_FUNCTION_ARGUMENT;
			case POSTFIELDS | COPYPOSTFIELDS:
				if (parameter == null || Std.isOfType(parameter, Bytes)) cast state.native.setBytes(option, parameter);
				else if (Std.isOfType(parameter, String)) cast state.native.setBytes(option, Bytes.ofString(parameter));
				else BAD_FUNCTION_ARGUMENT;
			default:
				switch (CurlNative.optionKind(option))
				{
					case 0 | 1 | 2:
						final value = CurlState.number(parameter);
						value == null ? BAD_FUNCTION_ARGUMENT : cast state.native.setNumber(option, value);
					case 4:
						parameter == null || Std.isOfType(parameter, String) ? cast state.native.setString(option, parameter) : BAD_FUNCTION_ARGUMENT;
					case 5:
						parameter == null || Std.isOfType(parameter, Array) ? cast state.native.setList(option, parameter) : BAD_FUNCTION_ARGUMENT;
					default: UNKNOWN_OPTION;
				}
		};
		#else
		return cast 0;
		#end
	}

	public static function strerror(code:CURLCode):String
	{
		return #if (lime_cffi && lime_curl && (hl || cpp) && !macro) CurlNative.strerror(code) #else null #end;
	}

	public function unescape(url:String, inLength:Int, outLength:Int):String
	{
		return #if (lime_cffi && lime_curl && (hl || cpp) && !macro) state?.native.escape(url, inLength, true) #else null #end;
	}

	public static function version():String
	{
		return #if (lime_cffi && lime_curl && (hl || cpp) && !macro) CurlNative.version() #else null #end;
	}

	#if (lime >= "8.4.0-rc.1")
	/**
		What libcurl wrote to this handle's error buffer, which
		`setOption(ERRORBUFFER, true)` turns on: why the last transfer failed,
		in more detail than `strerror` gives for its code, or `""` if it did not
		fail. `null` while the error buffer is off, as it is by default and
		after `reset`. Read it once the transfer is over.
	**/
	public function getErrorBuffer():String
	{
		#if (lime_cffi && lime_curl && (hl || cpp) && !macro)
		return state == null || !state.native.available() ? null : state.native.errorBuffer();
		#else
		return null;
		#end
	}
	#end

	public static function versionInfo(type:CURLVersion):Dynamic
	{
		// As Lime 8.4: age, features and versionNum from curl_version_info
		return #if (lime_cffi && lime_curl && (hl || cpp) && !macro) CurlNative.versionInfo(cast(type, Int)) #else null #end;
	}

	#if (lime_cffi && lime_curl && (hl || cpp) && !macro)
	private function setCallback(option:CURLOption, parameter:Dynamic):CURLCode
	{
		if (parameter != null && !Reflect.isFunction(parameter)) return BAD_FUNCTION_ARGUMENT;
		final code:CURLCode = cast state.native.setCallback(option, parameter != null);
		if (code != OK) return code;
		switch (option)
		{
			case HEADERFUNCTION:
				final callback:CURL->String->Void = cast parameter;
				state.header = callback == null ? null : line -> callback(this, line);
			case WRITEFUNCTION:
				final callback:CURL->Bytes->Int = cast parameter;
				state.write = callback == null ? null : bytes -> callback(this, bytes);
			case PROGRESSFUNCTION:
				final callback:CURL->Float->Float->Float->Float->Void = cast parameter;
				state.progress = callback == null ? null : (a, b, c, d) -> callback(this, a, b, c, d);
			case XFERINFOFUNCTION:
				final callback:CURL->Int->Int->Int->Int->Int = cast parameter;
				state.transfer = callback == null ? null : (a, b, c, d) -> callback(this, a, b, c, d);
			default:
		}
		return code;
	}
	#end
}

#if (lime_cffi && lime_curl && (hl || cpp) && !macro)
@:noCompletion
class CurlState extends ManagedHandle
{
	public final native:CurlNative;
	public var owner:CURLMulti;
	public var header:String->Void;
	public var write:Bytes->Int;
	public var progress:Float->Float->Float->Float->Void;
	public var transfer:Int->Int->Int->Int->Int;

	public function new(native:CurlNative)
	{
		super();
		this.native = native;
	}

	public static function number(value:Dynamic):Null<Float>
	{
		if (Std.isOfType(value, Bool)) return (value:Bool) ? 1.0 : 0.0;
		if (Std.isOfType(value, Int) || Std.isOfType(value, Float)) return value;
		return null;
	}

	public function clearCallbacks():Void
	{
		header = null;
		write = null;
		progress = null;
		transfer = null;
	}

	// Set when the write function took less than it was given, which ends the transfer as WRITE_ERROR
	private var aborted = false;

	/**
		Runs the transfer as Lime 8.4's `curl_easy_perform` does, handing the headers and body to their functions as
		they arrive (#2605). The handle runs on a multi handle of its own, and the functions are called from Haxe
		between curl's turns, never from inside curl, so they may call any method of the handle, `cleanup()` included.
	**/
	public function perform():Int
	{
		// A handle a CURLMulti holds, or one cleaned up, is refused by curl itself
		if (owner != null || !native.available()) return native.perform();
		final multi = new CurlNativeMulti();
		if (multi.add(native) != 0)
		{
			final status = native.perform();
			flush();
			return status;
		}
		aborted = false;
		var status = -1;
		try
		{
			while (status < 0)
			{
				multi.perform();
				flush();
				// cleanup() from one of the functions closed the handle, which left the multi handle with it
				if (!native.available()) return ABORTED_BY_CALLBACK;
				if (aborted) status = WRITE_ERROR;
				else
				{
					final done = multi.read([native]);
					if (done != null) status = done.code;
					else multi.wait(1000);
				}
			}
		}
		catch (error:Dynamic)
		{
			// A function that throws leaves the handle free to use again, not held by a multi handle nobody has
			if (native.available()) multi.remove(native);
			throw error;
		}
		multi.remove(native);
		return status;
	}

	private static inline var WRITE_ERROR = 23;
	private static inline var ABORTED_BY_CALLBACK = 42;
	private static inline var WRITEFUNC_PAUSE = 0x10000001;

	public function flush():Void
	{
		if (header != null)
		{
			final text = native.read(true)?.toString();
			if (text != null && text.length > 0)
			{
				var start = 0;
				var end = text.indexOf("\n");
				// The function is read again for each line, so cleanup() or reset() from it stops the lines after
				while (end >= 0 && header != null)
				{
					header(text.substring(start, end + 1));
					start = end + 1;
					end = text.indexOf("\n", start);
				}
				if (start < text.length && header != null) header(text.substr(start));
			}
		}
		if (write != null)
		{
			final bytes = native.read(false);
			// Lime's write function returns what it took: anything else ends the transfer, as curl's does
			if (bytes != null && bytes.length > 0)
			{
				final taken = write(bytes);
				// CURL_WRITEFUNC_PAUSE asks for a pause rather than an end
				if (taken != bytes.length && taken != WRITEFUNC_PAUSE) aborted = true;
			}
		}
		if (progress != null)
			progress(native.progress(false, 0), native.progress(false, 1), native.progress(false, 2), native.progress(false, 3));
		if (transfer != null)
			transfer(Std.int(native.progress(true, 0)), Std.int(native.progress(true, 1)), Std.int(native.progress(true, 2)), Std.int(native.progress(true, 3)));
	}
}
#end
#end
