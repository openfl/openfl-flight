import haxe.io.Bytes;
import openfl.utils.ByteArray;
import openfl.utils.CompressionAlgorithm;

class NativeByteArrayProbe {
	static function main():Void {
		var source = Bytes.ofHex("fe19");
		var loaded = ByteArray.loadFromBytes(source);
		var bytes = loaded.result();
		if (!loaded.isComplete || bytes == null || bytes.length != 2 || bytes.position != 0)
			throw "Expected a complete ByteArray at its initial position";
		if (bytes.readUnsignedByte() != 254 || bytes.readUnsignedByte() != 25)
			throw "ByteArray.loadFromBytes changed the payload";

		for (algorithm in [CompressionAlgorithm.ZLIB, CompressionAlgorithm.DEFLATE]) {
			var bytes = new ByteArray();
			bytes.compress(algorithm);
			if (bytes.length == 0 || bytes.position != bytes.length)
				throw 'Expected a complete empty stream for ${(algorithm : String)}';
			bytes.uncompress(algorithm);
			if (bytes.length != 0 || bytes.position != 0)
				throw 'Expected an empty decoded buffer for ${(algorithm : String)}';
		}
		Sys.println("Native ByteArray in-memory loading and empty compression passed");
	}
}
