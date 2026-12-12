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
@:forward(bytes, offset)
@:transitive
abstract DataPointer(BytePointerData)
{
	#if (cpp && !cppia && !doc_gen)
	@:generic @:from @:noCompletion public static inline function fromPointer<T>(pointer:Pointer<T>):DataPointer
	{
		return fromAddress(untyped __cpp__("static_cast<double>(reinterpret_cast<uintptr_t>({0}))", pointer.ptr));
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
		return fromBytes(buffer);

	@:from @:noCompletion public static function fromBytes(bytes:Bytes):DataPointer
		return cast new BytePointerData(bytes, 0);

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
		return address == 0 ? fromInt(0) : cast new NativeAddress(address, owner);

	@:to private function toNumber():Float
	{
		if (this == null) return 0;
		final nativeAddress = Std.downcast(this, NativeAddress);
		if (nativeAddress != null) return nativeAddress.address;
		if (this.bytes == null) return this.offset;
		#if hl
		final address = this.bytes.b.address();
		final low = address.low < 0 ? address.low + 4294967296.0 : address.low;
		return address.high * 4294967296.0 + low + this.offset;
		#else
		final bytes = cpp.Pointer.ofArray(this.bytes.b);
		final address:Float = untyped __cpp__("static_cast<double>(reinterpret_cast<uintptr_t>({0}))", bytes.ptr);
		return address + this.offset;
		#end
	}

	@:allow(lime.utils.Bytes)
	@:allow(lime.text.harfbuzz.HBBlob)
	private static function externalAddress(pointer:BytePointerData):Float
	{
		final nativeAddress = Std.downcast(pointer, NativeAddress);
		return nativeAddress == null ? 0 : nativeAddress.address;
	}

	@:op(A + B) private static function add(pointer:DataPointer, offset:Int):DataPointer
	{
		if (equals(pointer, 0)) return fromInt(0);
		final nativeAddress = Std.downcast((cast pointer : BytePointerData), NativeAddress);
		if (nativeAddress != null) return fromAddress(nativeAddress.address + offset, nativeAddress.owner);
		return cast new BytePointerData(pointer.bytes, pointer.offset + offset);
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
	public final address:Float;
	// Keep a CFFI extension's handle alive while any derived address needs it.
	public final owner:Dynamic;

	public function new(address:Float, owner:Dynamic)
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
