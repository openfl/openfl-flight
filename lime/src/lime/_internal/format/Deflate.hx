package lime._internal.format;

import haxe.io.Bytes;

/**
	Lime 8.4's raw deflate (`lime._internal.format.Deflate`, MIT). lime-flight compresses and decompresses through
	`lime.utils.Bytes`, which Lime's own `Bytes` routes here, so both give the same streams.
**/
#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
class Deflate
{
	/**
		Compresses `bytes`. `level` is 0 to 9, from storing the data to the best compression,
		or -1 for this target's default. Flash ignores it.
	**/
	public static function compress(bytes:Bytes, level:Int = -1):Bytes
	{
		if (level < -1) level = 0;
		if (level > 9) level = 9;
		return (bytes : lime.utils.Bytes).compress(DEFLATE #if (lime >= "8.4.0-rc.1"), level #end);
	}

	public static function decompress(bytes:Bytes):Bytes
	{
		return (bytes : lime.utils.Bytes).decompress(DEFLATE);
	}
}
