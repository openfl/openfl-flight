import haxe.io.Bytes;
import openfl.errors.IOError;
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
		var corrupt = Bytes.ofHex("789c63602e484c01000287013a00000002870139");
		var invalid = ByteArray.fromBytes(corrupt);
		invalid.position = 2;
		try {
			invalid.uncompress();
			throw "Expected a corrupt zlib stream to throw IOError";
		} catch (error:IOError) {
			if (error.errorID != 2058 || error.message != "There was an error decompressing the data.")
				throw error;
		}
		if (invalid.length != corrupt.length || invalid.position != 2)
			throw "Expected the original length and position after a failed decompress";
		invalid.position = 0;
		for (i in 0...corrupt.length)
			if (invalid.readUnsignedByte() != corrupt.get(i))
				throw "Expected the original bytes after a failed decompress";

		Sys.println("Native ByteArray in-memory loading, empty compression and zlib trailer checks passed");
	}
}
