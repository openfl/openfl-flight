package lime._internal.format;

#if (js && flight_esm)
import haxe.io.Bytes;
import js.lib.Uint8Array;

@:jsImport("@openfl/lime-pako", "default")
private extern class Pako
{
	public static function deflate(input:Uint8Array, options:{level:Int, raw:Bool}):Uint8Array;
}

@:noCompletion
class BrowserDeflate
{
	public static function encode(bytes:Bytes, raw:Bool, level:Int):Bytes
	{
		final input = new Uint8Array(bytes.getData(), 0, bytes.length);
		final result = Pako.deflate(input, {level: level, raw: raw});
		return Bytes.ofData(result.buffer.slice(result.byteOffset, result.byteOffset + result.byteLength));
	}
}
#end
