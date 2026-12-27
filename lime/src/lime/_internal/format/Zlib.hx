package lime._internal.format;

import haxe.io.Bytes;

/**
	Lime 8.4's internal zlib helper, which its tools (`IconHelper`) call. lime-flight compresses through
	`lime.utils.Bytes`, the same zlib streams Lime's own helper makes, on every target.
**/
@:noCompletion
class Zlib
{
	/**
		Compresses `bytes`. `level` is 0 to 9, from storing the data to the best compression,
		or -1 for this target's default.
	**/
	public static function compress(bytes:Bytes, level:Int = -1):Bytes
	{
		if (bytes == null) return null;
		if (level < -1) level = 0;
		if (level > 9) level = 9;
		return (bytes : lime.utils.Bytes).compress(ZLIB, level);
	}

	public static function decompress(bytes:Bytes):Bytes
	{
		if (bytes == null) return null;
		return (bytes : lime.utils.Bytes).decompress(ZLIB);
	}
}
