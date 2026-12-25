package crossbyte._internal.brotli;

import haxe.io.Bytes;

/**
	lime-flight patch (openfl-flight, 2026-12-25): CrossByte's pure Haxe Brotli codec (about 4 MB of source, mostly
	dictionary tables) is left out of the copy carried in lime/tools/vendor. The tools only use CrossByte to serve
	lime test html5, a development server that does not need `br`: with no native codec, CrossByte prefers gzip
	(HTTPRequestHandler), and a client that accepts only `br` gets the body unencoded, as when an encoder fails. The
	class keeps CrossByte's API; compressing or decompressing Brotli throws.
**/
@:noCompletion
class Brotli {
	public static inline function isNativeAvailable():Bool {
		return false;
	}

	public static inline function backendName():String {
		return "none";
	}

	public static function compress(bytes:Bytes, quality:Int = 4):Bytes {
		throw new crossbyte.errors.IOError("Brotli is not included in lime-flight's tools");
	}

	public static function decompress(bytes:Bytes, maxOutputSize:UInt = 0):Bytes {
		throw new crossbyte.errors.IOError("Brotli is not included in lime-flight's tools");
	}
}
