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

		// Zlib encoding of the big-endian UTF string "pad", followed by arbitrary data.
		var packed = ByteArray.fromBytes(Bytes.ofHex("789c63602e484c010002870139abcdef"));
		packed.endian = BIG_ENDIAN;
		packed.uncompress();
		if (packed.position != 0 || packed.readUTF() != "pad" || packed.bytesAvailable != 0)
			throw "Expected zlib to ignore bytes after the stream checksum";

		// A valid checksum in the suffix cannot replace a corrupt checksum at the stream end.
		var invalid = ByteArray.fromBytes(Bytes.ofHex("789c63602e484c01000287013a00000002870139"));
		invalid.uncompress();
		if (invalid.length != 20 || invalid.readUnsignedByte() != 0x78)
			throw "Expected a corrupt zlib stream to leave the original data intact";

		Sys.println("Native ByteArray in-memory loading, empty compression and zlib trailer checks passed");
	}
}
