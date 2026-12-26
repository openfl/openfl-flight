package lime._internal.flight;

#if (hl || cpp)
import haxe.io.Bytes;
import haxe.io.BytesBuffer;

#if hl
private typedef EasyHandle = hl.Abstract<"flighthost_curl_easy">;
private typedef MultiHandle = hl.Abstract<"flighthost_curl_multi">;
private typedef BytePointer = hl.Bytes;
#else
@:include("flighthost_curl.h")
@:native("FlighthostCurl")
private extern class EasyPointer {}
@:include("flighthost_curl.h")
@:native("FlighthostCurlMulti")
private extern class MultiPointer {}
private typedef EasyHandle = cpp.Star<EasyPointer>;
private typedef MultiHandle = cpp.Star<MultiPointer>;
private typedef BytePointer = cpp.RawPointer<cpp.UInt8>;
#end

@:noCompletion
@:unreflective
class CurlNative
{
	private var handle:EasyHandle;

	public function new(allocate:Bool = true)
	{
		handle = allocate ? CurlAbi.create() : null;
		#if cpp
		cpp.vm.Gc.setFinalizer(this, cpp.Callable.fromStaticFunction(finalize));
		#end
	}

	#if cpp
	private static function finalize(curl:CurlNative):Void curl.close();
	#end

	public function available():Bool return handle != null;

	public function clone():CurlNative
	{
		final copy = CurlAbi.clone(handle);
		if (copy == null) return null;
		final result = new CurlNative(false);
		result.handle = copy;
		return result;
	}

	public function close():Void
	{
		if (handle == null) return;
		final previous = handle;
		handle = null;
		CurlAbi.close(previous);
	}

	public function reset():Void CurlAbi.reset(handle);

	public function perform():Int
	{
		#if hl hl.Gc.blocking(true); #elseif cpp cpp.vm.Gc.enterGCFreeZone(); #end
		final status = CurlAbi.perform(handle);
		#if hl hl.Gc.blocking(false); #elseif cpp cpp.vm.Gc.exitGCFreeZone(); #end
		return status;
	}

	public function pause(mask:Int):Int return CurlAbi.pause(handle, mask);
	public static function init(flags:Int):Int return CurlAbi.globalInit(flags);
	public static function cleanup():Void CurlAbi.globalCleanup();
	public static function date(text:String, now:Int):Float return CurlAbi.getDate(pointer(encode(text)), now);
	public static function optionKind(option:Int):Int return CurlAbi.optionKind(option);
	public function setNumber(option:Int, value:Float):Int return CurlAbi.setNumber(handle, option, value);
	public function setString(option:Int, value:String):Int return CurlAbi.setString(handle, option, pointer(encode(value)));

	public function setList(option:Int, items:Array<String>):Int
	{
		final buffer = new BytesBuffer();
		if (items != null)
		{
			for (item in items)
			{
				if (item == null || item.indexOf("\x00") >= 0) return 43;
				buffer.addString(item);
				buffer.addByte(0);
			}
		}
		final data = buffer.getBytes();
		return CurlAbi.setList(handle, option, pointer(data), data.length);
	}

	public function setBytes(option:Int, value:Bytes):Int
	{
		final length = value == null ? 0 : value.length;
		final data = value != null && length == 0 ? Bytes.alloc(1) : value;
		return CurlAbi.setBytes(handle, option, pointer(data), length);
	}

	public function setCallback(option:Int, enabled:Bool):Int return CurlAbi.setCallback(handle, option, enabled ? 1 : 0);
	public function infoNumber(info:Int):Float return CurlAbi.infoNumber(handle, info);
	public function infoString(info:Int):String return text((bytes, length) -> CurlAbi.infoString(handle, info, pointer(bytes), length));

	public function infoList(info:Int):Array<String>
	{
		final data = collect((bytes, length) -> CurlAbi.infoList(handle, info, pointer(bytes), length));
		if (data == null) return null;
		final values:Array<String> = [];
		var start = 0;
		for (index in 0...data.length)
		{
			if (data.get(index) != 0) continue;
			values.push(data.getString(start, index - start));
			start = index + 1;
		}
		return values;
	}

	public static function version():String return text((bytes, length) -> CurlAbi.version(pointer(bytes), length));

	/** The authorities every transfer trusts, as PEM: the system's, or Lime's own where those cannot be read **/
	public static function certificates():String return text((bytes, length) -> CurlAbi.certificates(pointer(bytes), length));

	/** curl's version record as Lime 8.4 gives it: age, features and versionNum, or null **/
	public static function versionInfo(type:Int):Dynamic
	{
		final bytes = Bytes.alloc(12);
		if (CurlAbi.versionInfo(type, pointer(bytes)) == 0) return null;
		return {age: bytes.getInt32(0), features: bytes.getInt32(4), versionNum: bytes.getInt32(8)};
	}
	public static function strerror(code:Int):String return text((bytes, length) -> CurlAbi.error(code, pointer(bytes), length));

	public function escape(value:String, length:Int, decode:Bool):String
	{
		final source = encode(value);
		if (source == null || length < 0 || length >= source.length) return null;
		if (!decode) return text((bytes, capacity) -> CurlAbi.escape(handle, 0, pointer(source), length, pointer(bytes), capacity));
		// An unescaped %00 is a zero byte the string keeps, which Bytes.toString would end the string at on HashLink
		final decoded = collect((bytes, capacity) -> CurlAbi.escape(handle, 1, pointer(source), length, pointer(bytes), capacity));
		return decoded == null ? null : utf8String(decoded);
	}

	/** The UTF-8 text `bytes` hold, zero bytes included; an invalid sequence becomes U+FFFD **/
	private static function utf8String(bytes:Bytes):String
	{
		final text = new StringBuf();
		var index = 0;
		while (index < bytes.length)
		{
			final first = bytes.get(index);
			final needed = first < 0x80 ? 0 : first >= 0xF0 && first <= 0xF4 ? 3 : first >= 0xE0 ? 2 : first >= 0xC2 && first < 0xE0 ? 1 : -1;
			if (needed < 0)
			{
				text.addChar(0xFFFD);
				index++;
				continue;
			}
			var code = needed == 0 ? first : first & (0x3F >> needed);
			var valid = true;
			for (offset in 1...needed + 1)
			{
				if (index + offset >= bytes.length || bytes.get(index + offset) & 0xC0 != 0x80)
				{
					valid = false;
					break;
				}
				code = (code << 6) | (bytes.get(index + offset) & 0x3F);
			}
			if (!valid)
			{
				text.addChar(0xFFFD);
				index++;
				continue;
			}
			text.addChar(code);
			index += needed + 1;
		}
		return text.toString();
	}

	public function read(headers:Bool):Bytes return collect((bytes, length) -> CurlAbi.read(handle, headers ? 1 : 0, pointer(bytes), length));
	public function progress(transfer:Bool, index:Int):Float return CurlAbi.progress(handle, transfer ? 1 : 0, index);
	public function setErrorBuffer(enabled:Bool):Int return CurlAbi.setErrorBuffer(handle, enabled ? 1 : 0);
	/** What libcurl wrote to the error buffer, or null while it is off **/
	public function errorBuffer():String return text((bytes, length) -> CurlAbi.errorBuffer(handle, pointer(bytes), length));

	private static function encode(value:String):Bytes return value == null ? null : Bytes.ofString(value + "\x00");

	private static function text(copy:Bytes->Int->Int):String
	{
		final data = collect(copy);
		return data == null ? null : data.toString();
	}

	private static function collect(copy:Bytes->Int->Int):Bytes
	{
		final length = copy(null, 0);
		if (length < 0) return null;
		final data = Bytes.alloc(length);
		if (length > 0)
		{
			final written:Int = copy(data, length);
			if (written != length) return null;
		}
		return data;
	}

	@:allow(lime._internal.flight.CurlNativeMulti)
	private static inline function pointer(bytes:Bytes):BytePointer
	{
		if (bytes == null || bytes.length == 0) return null;
		return #if hl bytes.getData().bytes #else cpp.Pointer.ofArray(bytes.getData()).raw #end;
	}
}

@:noCompletion
@:unreflective
@:access(lime._internal.flight.CurlNative)
class CurlNativeMulti
{
	private var handle:MultiHandle;
	private final result = Bytes.alloc(4);

	public function new()
	{
		handle = CurlAbi.multiCreate();
		#if cpp
		cpp.vm.Gc.setFinalizer(this, cpp.Callable.fromStaticFunction(finalize));
		#end
	}

	#if cpp
	private static function finalize(multi:CurlNativeMulti):Void multi.close();
	#end

	private function close():Void
	{
		if (handle == null) return;
		final previous = handle;
		handle = null;
		CurlAbi.multiClose(previous);
	}

	public function add(curl:CurlNative):Int return CurlAbi.multiAdd(handle, curl.handle);
	public function remove(curl:CurlNative):Int return CurlAbi.multiRemove(handle, curl.handle);
	public function running():Int return CurlAbi.multiRunning(handle);
	public function setNumber(option:Int, value:Float):Int return CurlAbi.multiSetNumber(handle, option, value);

	public function perform():Int
	{
		#if hl hl.Gc.blocking(true); #elseif cpp cpp.vm.Gc.enterGCFreeZone(); #end
		final code = CurlAbi.multiPerform(handle);
		#if hl hl.Gc.blocking(false); #elseif cpp cpp.vm.Gc.exitGCFreeZone(); #end
		return code;
	}

	public function wait(timeout:Int):Int
	{
		#if hl hl.Gc.blocking(true); #elseif cpp cpp.vm.Gc.enterGCFreeZone(); #end
		final code = CurlAbi.multiWait(handle, timeout);
		#if hl hl.Gc.blocking(false); #elseif cpp cpp.vm.Gc.exitGCFreeZone(); #end
		return code;
	}

	public function poll(timeout:Int):Int
	{
		#if hl hl.Gc.blocking(true); #elseif cpp cpp.vm.Gc.enterGCFreeZone(); #end
		final code = CurlAbi.multiPoll(handle, timeout);
		#if hl hl.Gc.blocking(false); #elseif cpp cpp.vm.Gc.exitGCFreeZone(); #end
		return code;
	}

	public function wakeup():Int return CurlAbi.multiWakeup(handle);

	public function read(members:Array<CurlNative>):{curl:CurlNative, code:Int}
	{
		final completed = CurlAbi.multiRead(handle, CurlNative.pointer(result));
		if (completed == null) return null;
		for (curl in members)
		{
			if (curl.handle == completed) return {curl: curl, code: result.getInt32(0)};
		}
		return null;
	}
}

@:build(lime._internal.flight.NativeBindingBuild.link("native/curl", "flighthost_curl", null, null, ["curl", "mbedtls", "zlib"]))
#if cpp
@:include("flighthost_curl.h")
#end
private extern class CurlAbi
{
	#if hl @:hlNative("flighthost_curl", "create") #else @:native("flighthost_curl_create") #end
	static function create():EasyHandle;

	#if hl @:hlNative("flighthost_curl", "clone") #else @:native("flighthost_curl_clone") #end
	static function clone(handle:EasyHandle):EasyHandle;

	#if hl @:hlNative("flighthost_curl", "close") #else @:native("flighthost_curl_close") #end
	static function close(handle:EasyHandle):Void;

	#if hl @:hlNative("flighthost_curl", "reset") #else @:native("flighthost_curl_reset") #end
	static function reset(handle:EasyHandle):Void;

	#if hl @:hlNative("flighthost_curl", "perform") #else @:native("flighthost_curl_perform") #end
	static function perform(handle:EasyHandle):Int;

	#if hl @:hlNative("flighthost_curl", "pause") #else @:native("flighthost_curl_pause") #end
	static function pause(handle:EasyHandle, mask:Int):Int;

	#if hl @:hlNative("flighthost_curl", "global_init") #else @:native("flighthost_curl_global_init") #end
	static function globalInit(flags:Int):Int;

	#if hl @:hlNative("flighthost_curl", "global_cleanup") #else @:native("flighthost_curl_global_cleanup") #end
	static function globalCleanup():Void;

	#if hl @:hlNative("flighthost_curl", "get_date") #else @:native("flighthost_curl_get_date") #end
	static function getDate(source:BytePointer, now:Int):Float;

	#if hl @:hlNative("flighthost_curl", "option_kind") #else @:native("flighthost_curl_option_kind") #end
	static function optionKind(option:Int):Int;

	#if hl @:hlNative("flighthost_curl", "set_number") #else @:native("flighthost_curl_set_number") #end
	static function setNumber(handle:EasyHandle, option:Int, value:Float):Int;

	#if hl @:hlNative("flighthost_curl", "set_string") #else @:native("flighthost_curl_set_string") #end
	static function setString(handle:EasyHandle, option:Int, value:BytePointer):Int;

	#if hl @:hlNative("flighthost_curl", "set_list") #else @:native("flighthost_curl_set_list") #end
	static function setList(handle:EasyHandle, option:Int, value:BytePointer, length:Int):Int;

	#if hl @:hlNative("flighthost_curl", "set_bytes") #else @:native("flighthost_curl_set_bytes") #end
	static function setBytes(handle:EasyHandle, option:Int, value:BytePointer, length:Int):Int;

	#if hl @:hlNative("flighthost_curl", "set_callback") #else @:native("flighthost_curl_set_callback") #end
	static function setCallback(handle:EasyHandle, option:Int, enabled:Int):Int;

	#if hl @:hlNative("flighthost_curl", "info_number") #else @:native("flighthost_curl_info_number") #end
	static function infoNumber(handle:EasyHandle, info:Int):Float;

	#if hl @:hlNative("flighthost_curl", "info_string") #else @:native("flighthost_curl_info_string") #end
	static function infoString(handle:EasyHandle, info:Int, bytes:BytePointer, length:Int):Int;

	#if hl @:hlNative("flighthost_curl", "info_list") #else @:native("flighthost_curl_info_list") #end
	static function infoList(handle:EasyHandle, info:Int, bytes:BytePointer, length:Int):Int;

	#if hl @:hlNative("flighthost_curl", "version") #else @:native("flighthost_curl_version") #end
	static function version(bytes:BytePointer, length:Int):Int;

	#if hl @:hlNative("flighthost_curl", "certificates") #else @:native("flighthost_curl_certificates") #end
	static function certificates(bytes:BytePointer, length:Int):Int;

	#if hl @:hlNative("flighthost_curl", "version_info") #else @:native("flighthost_curl_version_info") #end
	static function versionInfo(type:Int, bytes:BytePointer):Int;

	#if hl @:hlNative("flighthost_curl", "set_error_buffer") #else @:native("flighthost_curl_set_error_buffer") #end
	static function setErrorBuffer(handle:EasyHandle, enabled:Int):Int;

	#if hl @:hlNative("flighthost_curl", "error_buffer") #else @:native("flighthost_curl_error_buffer") #end
	static function errorBuffer(handle:EasyHandle, bytes:BytePointer, length:Int):Int;

	#if hl @:hlNative("flighthost_curl", "error") #else @:native("flighthost_curl_error") #end
	static function error(code:Int, bytes:BytePointer, length:Int):Int;

	#if hl @:hlNative("flighthost_curl", "escape") #else @:native("flighthost_curl_escape") #end
	static function escape(handle:EasyHandle, decode:Int, source:BytePointer, length:Int, bytes:BytePointer, capacity:Int):Int;

	#if hl @:hlNative("flighthost_curl", "read") #else @:native("flighthost_curl_read") #end
	static function read(handle:EasyHandle, headers:Int, bytes:BytePointer, capacity:Int):Int;

	#if hl @:hlNative("flighthost_curl", "progress") #else @:native("flighthost_curl_progress") #end
	static function progress(handle:EasyHandle, transfer:Int, index:Int):Float;

	#if hl @:hlNative("flighthost_curl", "multi_create") #else @:native("flighthost_curl_multi_create") #end
	static function multiCreate():MultiHandle;

	#if hl @:hlNative("flighthost_curl", "multi_close") #else @:native("flighthost_curl_multi_close") #end
	static function multiClose(multi:MultiHandle):Void;

	#if hl @:hlNative("flighthost_curl", "multi_add") #else @:native("flighthost_curl_multi_add") #end
	static function multiAdd(multi:MultiHandle, curl:EasyHandle):Int;

	#if hl @:hlNative("flighthost_curl", "multi_remove") #else @:native("flighthost_curl_multi_remove") #end
	static function multiRemove(multi:MultiHandle, curl:EasyHandle):Int;

	#if hl @:hlNative("flighthost_curl", "multi_perform") #else @:native("flighthost_curl_multi_perform") #end
	static function multiPerform(multi:MultiHandle):Int;

	#if hl @:hlNative("flighthost_curl", "multi_wait") #else @:native("flighthost_curl_multi_wait") #end
	static function multiWait(multi:MultiHandle, timeout:Int):Int;

	#if hl @:hlNative("flighthost_curl", "multi_poll") #else @:native("flighthost_curl_multi_poll") #end
	static function multiPoll(multi:MultiHandle, timeout:Int):Int;

	#if hl @:hlNative("flighthost_curl", "multi_wakeup") #else @:native("flighthost_curl_multi_wakeup") #end
	static function multiWakeup(multi:MultiHandle):Int;

	#if hl @:hlNative("flighthost_curl", "multi_running") #else @:native("flighthost_curl_multi_running") #end
	static function multiRunning(multi:MultiHandle):Int;

	#if hl @:hlNative("flighthost_curl", "multi_set_number") #else @:native("flighthost_curl_multi_set_number") #end
	static function multiSetNumber(multi:MultiHandle, option:Int, value:Float):Int;

	#if hl @:hlNative("flighthost_curl", "multi_read") #else @:native("flighthost_curl_multi_read") #end
	static function multiRead(multi:MultiHandle, result:BytePointer):EasyHandle;

}
#end
