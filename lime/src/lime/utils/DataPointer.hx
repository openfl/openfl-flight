package lime.utils;

import haxe.io.Bytes;
import haxe.io.BytesData;
#if !lime_doc_gen
import lime.system.CFFIPointer;
#end
import lime.utils.Bytes as LimeBytes;

#if (hl || cpp)
import lime.utils.BytePointer.BytePointerData;
#if (cpp && !cppia && !doc_gen)
import cpp.Pointer;
#end

/** A native byte address or an offset into a buffer. **/
@:access(haxe.io.Bytes)
@:transitive
abstract DataPointer(Dynamic)
{
	// The value is a BytePointerData (a buffer and an offset, or a NativeAddress), or a number a caller cast to
	// DataPointer, as Lime's own DataPointer is a number: __data reads either as a BytePointerData.
	#if (cpp && !cppia && !doc_gen)
	@:generic @:from @:noCompletion public static inline function fromPointer<T>(pointer:Pointer<T>):DataPointer
	{
		final high:Int = untyped __cpp__("(int)((unsigned long long)(uintptr_t){0} >> 32)", pointer.ptr);
		final low:Int = untyped __cpp__("(int)(unsigned int)(uintptr_t){0}", pointer.ptr);
		return fromNativeAddress(haxe.Int64.make(high, low));
	}
	#end

	@:from @:noCompletion public static function fromBytesPointer(pointer:BytePointer):DataPointer
	{
		if (pointer == null || pointer.bytes == null) return fromInt(0);
		return cast new BytePointerData(pointer.bytes, pointer.offset);
	}

	@:from @:noCompletion public static function fromArrayBufferView(arrayBufferView:ArrayBufferView):DataPointer
		return fromBytesPointer(BytePointer.fromArrayBufferView(arrayBufferView));

	@:from @:noCompletion public static function fromArrayBuffer(buffer:ArrayBuffer):DataPointer
		return buffer == null ? fromInt(0) : fromBytes(buffer);

	@:from @:noCompletion public static function fromBytes(bytes:Bytes):DataPointer
		return bytes == null ? fromInt(0) : cast new BytePointerData(bytes, 0);

	@:from @:noCompletion public static function fromBytesData(bytesData:BytesData):DataPointer
		return bytesData == null ? fromInt(0) : fromBytes(Bytes.ofData(bytesData));

	@:from @:noCompletion public static function fromLimeBytes(bytes:LimeBytes):DataPointer
		return fromBytes(bytes);

	#if !lime_doc_gen
	@:from @:noCompletion public static function fromCFFIPointer(pointer:CFFIPointer):DataPointer
	{
		final handle:Dynamic = pointer;
		if (handle == null || Std.isOfType(handle, lime.system.CFFIPointer.ManagedHandle)) return fromInt(0);
		return fromAddress(pointer.get(), handle);
	}
	#end

	public static function fromFile(path:String):DataPointer return fromBytes(LimeBytes.fromFile(path));

	@:from @:noCompletion private static function fromInt(value:Int):DataPointer return cast new BytePointerData(null, value);

	private static function fromAddress(address:Float, ?owner:Dynamic):DataPointer
		return fromNativeAddress(decodeNumber(address), owner);

	private static function fromNativeAddress(address:haxe.Int64, ?owner:Dynamic):DataPointer
		return address == 0 ? fromInt(0) : cast new NativeAddress(address, owner);

	/**
		The number an address is as a DataPointer, as Lime 8.4.0 gives it (project/include/utils/DataPointer.h): the
		address itself below 2^53, and for an address with its top byte set, as the heap gives on 64-bit Android from
		Android 11, the bits of a double from 2^53 up that keep every bit of it. The address itself is kept as an Int64,
		so a tagged one keeps its low bits through offsets and comparisons.
	**/
	private static function encodeNumber(address:haxe.Int64):Float
	{
		final high = address.high;
		final low = address.low;
		final lowValue:Float = low < 0 ? low + 4294967296.0 : low;
		if ((high >>> 21) == 0 || ((high >>> 20) & 0xF) != 0)
		{
			final highValue:Float = high < 0 ? high + 4294967296.0 : high;
			return highValue * 4294967296.0 + lowValue;
		}
		return haxe.io.FPHelper.i64ToDouble(low, 0x43400000 + (((high >>> 24) << 20) | (high & 0xFFFFF)));
	}

	// The address encodeNumber gave a number for
	private static function decodeNumber(number:Float):haxe.Int64
	{
		if (number < 9007199254740992.0) return haxe.Int64.fromFloat(number);
		final bits = haxe.io.FPHelper.doubleToI64(number);
		final value = bits.high - 0x43400000;
		return haxe.Int64.make(((value >>> 20) << 24) | (value & 0xFFFFF), bits.low);
	}

	/**
		The pointer as a BytePointerData. A number cast to DataPointer is a native address: calls that take data read
		from it, and calls that take an offset (a bound buffer's) use it as that number, as Lime passes its number to
		either. An Int converts to an offset, as before.
	**/
	private static function __data(pointer:DataPointer):BytePointerData
	{
		final value:Dynamic = pointer;
		if (value == null) return null;
		if (Std.isOfType(value, BytePointerData)) return value;
		final number:Float = value;
		return number == 0 ? null : new NativeAddress(decodeNumber(number), null);
	}

	/** The buffer a call reads or writes: a native address is viewed as length bytes from it **/
	@:allow(lime) private static function __bytesOf(pointer:DataPointer, length:Int = 0x7FFFFFFF):Bytes
	{
		final data = __data(pointer);
		if (data == null) return null;
		final nativeAddress = Std.downcast(data, NativeAddress);
		return nativeAddress == null ? data.bytes : addressBytes(nativeAddress.address, length);
	}

	/** The offset into __bytesOf's buffer, or the number a call takes as an offset when there is no buffer **/
	@:allow(lime) private static function __offsetOf(pointer:DataPointer):Int
	{
		final data = __data(pointer);
		return data == null || Std.isOfType(data, NativeAddress) ? 0 : data.offset;
	}

	/** Whether the pointer refers to a Haxe buffer rather than a number **/
	@:allow(lime) private static function __hasBuffer(pointer:DataPointer):Bool
	{
		final data = __data(pointer);
		return data != null && data.bytes != null;
	}

	/** A call taking an offset (a bound buffer's): the pointer's number, which is what Lime passes **/
	@:allow(lime) private static function __numberOf(pointer:DataPointer):Int
	{
		final data = __data(pointer);
		if (data == null) return 0;
		final nativeAddress = Std.downcast(data, NativeAddress);
		return nativeAddress == null ? data.offset : nativeAddress.address.low;
	}

	private static function addressBytes(address:haxe.Int64, length:Int):Bytes
	{
		#if hl
		final view = hl.Bytes.fromAddress(address);
		return new Bytes(view, length);
		#else
		final high = address.high;
		final low = address.low;
		final view:Array<cpp.UInt8> = [];
		cpp.NativeArray.setUnmanagedData(view, cpp.ConstPointer.fromRaw(untyped __cpp__(
			"(unsigned char *)(uintptr_t)(((unsigned long long)(unsigned int){0} << 32) | (unsigned long long)(unsigned int){1})", high,
			low)), length);
		return Bytes.ofData(cast view);
		#end
	}

	@:to private function toNumber():Float
	{
		final data = __data(cast this);
		if (data == null) return 0;
		final nativeAddress = Std.downcast(data, NativeAddress);
		if (nativeAddress != null) return encodeNumber(nativeAddress.address);
		if (data.bytes == null) return data.offset;
		#if hl
		final address = data.bytes.b.address();
		final low = address.low < 0 ? address.low + 4294967296.0 : address.low;
		return address.high * 4294967296.0 + low + data.offset;
		#else
		final bytes = cpp.Pointer.ofArray(data.bytes.b);
		final address:Float = untyped __cpp__("static_cast<double>(reinterpret_cast<uintptr_t>({0}))", bytes.ptr);
		return address + data.offset;
		#end
	}

	@:allow(lime.utils.Bytes)
	@:allow(lime.text.harfbuzz.HBBlob)
	private static function externalAddress(pointer:BytePointerData):Float
	{
		final nativeAddress = Std.downcast(pointer, NativeAddress);
		return nativeAddress == null ? 0 : encodeNumber(nativeAddress.address);
	}

	@:op(A + B) private static function add(pointer:DataPointer, offset:Int):DataPointer
	{
		final data = __data(pointer);
		if (data == null) return fromInt(0);
		final nativeAddress = Std.downcast(data, NativeAddress);
		if (nativeAddress != null) return fromNativeAddress(haxe.Int64.add(nativeAddress.address, haxe.Int64.ofInt(offset)), nativeAddress.owner);
		return cast new BytePointerData(data.bytes, data.offset + offset);
	}

	@:op(A - B) private static function subtract(pointer:DataPointer, offset:Int):DataPointer
		return add(pointer, -offset);

	@:op(A + B) private static function addPointer(pointer:DataPointer, offset:DataPointer):DataPointer
		return add(pointer, Std.int(offset.toNumber()));

	@:op(A - B) private static function subtractPointer(pointer:DataPointer, offset:DataPointer):DataPointer
		return subtract(pointer, Std.int(offset.toNumber()));

	@:op(A == B) private static function equals(pointer:DataPointer, offset:Int):Bool
		return pointer.toNumber() == offset;

	@:op(A == B) private static function equalsPointer(a:DataPointer, b:DataPointer):Bool
		return a.toNumber() == b.toNumber();

	@:op(A != B) private static function notEquals(pointer:DataPointer, offset:Int):Bool
		return !equals(pointer, offset);

	@:op(A != B) private static function notEqualsPointer(a:DataPointer, b:DataPointer):Bool
		return !equalsPointer(a, b);

	@:op(A > B) private static inline function greaterThan(pointer:DataPointer, address:Int):Bool
		return pointer.toNumber() > address;

	@:op(A >= B) private static inline function greaterThanOrEqual(pointer:DataPointer, address:Int):Bool
		return pointer.toNumber() >= address;

	@:op(A < B) private static inline function lessThan(pointer:DataPointer, address:Int):Bool
		return pointer.toNumber() < address;

	@:op(A <= B) private static inline function lessThanOrEqual(pointer:DataPointer, address:Int):Bool
		return pointer.toNumber() <= address;

	#if !lime_doc_gen
	@:op(A > B) private static inline function greaterThanPointer(pointer:DataPointer, address:CFFIPointer):Bool
		return pointer.toNumber() > address.get();

	@:op(A >= B) private static inline function greaterThanOrEqualPointer(pointer:DataPointer, address:CFFIPointer):Bool
		return pointer.toNumber() >= address.get();

	@:op(A < B) private static inline function lessThanPointer(pointer:DataPointer, address:CFFIPointer):Bool
		return pointer.toNumber() < address.get();

	@:op(A <= B) private static inline function lessThanOrEqualPointer(pointer:DataPointer, address:CFFIPointer):Bool
		return pointer.toNumber() <= address.get();
	#end
}

private class NativeAddress extends BytePointerData
{
	public final address:haxe.Int64;
	// Keep a CFFI extension's handle alive while any derived address needs it.
	public final owner:Dynamic;

	public function new(address:haxe.Int64, owner:Dynamic)
	{
		super(null, 0);
		this.address = address;
		this.owner = owner;
	}
}
#else
/** A byte offset passed to the browser's WebGL commands. **/
@:access(haxe.io.Bytes)
@:transitive
abstract DataPointer(DataPointerType) to DataPointerType
{
	@:from @:noCompletion private static inline function fromFloat(value:Float):DataPointer
	{
		return cast value;
	}

	// Targets without the native loader cannot expose memory addresses.
	@:from @:noCompletion public static function fromBytesPointer(pointer:BytePointer):DataPointer return 0;
	@:from @:noCompletion public static function fromArrayBufferView(arrayBufferView:ArrayBufferView):DataPointer return 0;
	@:from @:noCompletion public static function fromArrayBuffer(buffer:ArrayBuffer):DataPointer return 0;
	@:from @:noCompletion public static function fromBytes(bytes:Bytes):DataPointer return 0;
	@:from @:noCompletion public static function fromBytesData(bytesData:BytesData):DataPointer return 0;
	@:from @:noCompletion public static function fromLimeBytes(bytes:LimeBytes):DataPointer return 0;
	#if !lime_doc_gen
	@:from @:noCompletion public static function fromCFFIPointer(pointer:CFFIPointer):DataPointer return 0;
	#end
	public static function fromFile(path:String):DataPointer return 0;
}

private typedef DataPointerType = Int;
#end
