package lime.utils;

#if (js && html5)
/** A byte offset passed to the browser's WebGL commands. **/
@:transitive
abstract DataPointer(Int) to Int
{
	@:from private static inline function fromFloat(value:Float):DataPointer
	{
		return cast value;
	}
}
#elseif (hl || cpp)
import haxe.io.Bytes;
import haxe.io.BytesData;
import lime.utils.BytePointer.BytePointerData;

/** Keeps the backing bytes alive while a native facade uses a byte offset. **/
@:forward(bytes, offset)
@:transitive
abstract DataPointer(BytePointerData)
{
	@:from public static function fromBytesPointer(pointer:BytePointer):DataPointer return cast pointer;
	@:from public static function fromArrayBufferView(view:ArrayBufferView):DataPointer return fromBytesPointer(BytePointer.fromArrayBufferView(view));
	@:from public static function fromArrayBuffer(buffer:ArrayBuffer):DataPointer return fromBytesPointer(BytePointer.fromArrayBuffer(buffer));
	@:from public static function fromBytes(bytes:Bytes):DataPointer return fromBytesPointer(BytePointer.fromBytes(bytes));
	@:from public static function fromBytesData(bytesData:BytesData):DataPointer return fromBytesPointer(BytePointer.fromBytesData(bytesData));
	@:from public static function fromLimeBytes(bytes:lime.utils.Bytes):DataPointer return fromBytesPointer(BytePointer.fromLimeBytes(bytes));
	public static function fromFile(path:String):DataPointer return fromBytesPointer(BytePointer.fromFile(path));

	@:from private static function fromInt(offset:Int):DataPointer return cast new BytePointerData(null, offset);
	@:op(A + B) private static function add(pointer:DataPointer, offset:Int):DataPointer
		return cast new BytePointerData(pointer.bytes, pointer.offset + offset);
	@:op(A - B) private static function subtract(pointer:DataPointer, offset:Int):DataPointer
		return cast new BytePointerData(pointer.bytes, pointer.offset - offset);
}
#end
