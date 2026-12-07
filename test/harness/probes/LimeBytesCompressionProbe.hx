import lime.utils.Bytes;
import lime.utils.CompressionAlgorithm;

class LimeBytesCompressionProbe
{
	static function main():Void
	{
		final input:Bytes = haxe.io.Bytes.ofHex("466c69676874cf8000ff466c69676874");
		final formats:Array<CompressionAlgorithm> = [DEFLATE, GZIP, ZLIB];
		#if !eval
		formats.push(LZMA);
		#end
		for (format in formats)
		{
			final encoded = input.compress(format);
			if (encoded == null || encoded.length == 0) throw 'Cannot compress bytes with $format';
			final decoded = encoded.decompress(format);
			if (decoded == null || decoded.toHex() != input.toHex()) throw 'Incorrect bytes from $format';
		}
		final external:Bytes = haxe.io.Bytes.ofHex("1f8b08000000000002ff73cbc94ccf2839dfc0f0df0dcc02006cf2dfae10000000");
		final gzip = external.decompress(GZIP);
		if (gzip == null || gzip.toHex() != input.toHex()) throw "Could not read foreign gzip stream.";
		#if (lime_flight && lime_cffi && (hl || cpp))
		final backing = new lime.utils.BytePointer(input, 2);
		final copied = Bytes.__fromNativePointer(backing, 3);
		if (copied.toHex() != input.sub(2, 3).toHex()) throw "Pointer copy lost the byte offset.";
		copied.set(0, 0);
		if (input.get(2) == 0) throw "Pointer copy changed the original buffer.";
		#if hl
		final address = input.getData().bytes.address();
		final value:Float = address.high * 4294967296.0 + (address.low >>> 1) * 2.0 + (address.low & 1);
		#else
		final pointer = cpp.Pointer.ofArray(input.getData()).raw;
		final value:Float = untyped __cpp__("static_cast<double>(reinterpret_cast<uintptr_t>({0}))", pointer);
		#end
		if (Bytes.__fromNativePointer(value, input.length).toHex() != input.toHex()) throw "Native address copy changed bytes.";
		#end
		#if html5
		js.Browser.document.body.dataset.flightApp = "pass";
		#else
		Sys.println("PASS Lime byte compression and external gzip interoperability");
		#end
	}
}
