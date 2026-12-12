package lime.utils;

import haxe.io.Bytes;
import haxe.io.BytesData;
#if !lime_doc_gen
import lime.system.CFFIPointer;
#end
import lime.utils.Bytes as LimeBytes;

#if (hl || cpp)
import lime.utils.BytePointer.BytePointerData;

/** Keeps the backing bytes alive while a native facade uses a byte offset. **/
@:access(haxe.io.Bytes)
@:forward(bytes, offset)
@:transitive
abstract DataPointer(BytePointerData)
{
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

	public static function fromFile(path:String):DataPointer return fromBytes(LimeBytes.fromFile(path));

	@:from @:noCompletion private static function fromInt(value:Int):DataPointer return cast new BytePointerData(null, value);

	@:op(A + B) private static function add(pointer:DataPointer, offset:Int):DataPointer
	{
		if (equals(pointer, 0)) return fromInt(0);
		return cast new BytePointerData(pointer.bytes, pointer.offset + offset);
	}

	@:op(A - B) private static function subtract(pointer:DataPointer, offset:Int):DataPointer
		return add(pointer, -offset);

	@:op(A == B) private static function equals(pointer:DataPointer, offset:Int):Bool
	{
		final value:BytePointerData = cast pointer;
		return value == null ? offset == 0 : value.bytes == null && value.offset == offset;
	}

	@:op(A == B) private static function equalsPointer(a:DataPointer, b:DataPointer):Bool
	{
		final left:BytePointerData = cast a;
		final right:BytePointerData = cast b;
		if (left == null || left.bytes == null) return equals(b, left == null ? 0 : left.offset);
		return right != null && right.bytes != null && left.bytes.b == right.bytes.b && left.offset == right.offset;
	}

	@:op(A != B) private static function notEquals(pointer:DataPointer, offset:Int):Bool
		return !equals(pointer, offset);

	@:op(A != B) private static function notEqualsPointer(a:DataPointer, b:DataPointer):Bool
		return !equalsPointer(a, b);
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
