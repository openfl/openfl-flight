package lime.utils;

import haxe.io.Bytes as HaxeBytes;
import haxe.io.BytesData;
import flighthost.Gzip;
#if (flight >= "0.6.0" && (js || hl || cpp))
import flighthost.CompressionBuffers;
import flight.Compression.compressDeflate;
import flight.Compression.compressDeflateZlib;
import flight.Compression.compressLzma;
import flight.Compression.decompressDeflate;
import flight.Compression.decompressLzma;
#if !js
import flight.CompressionFraming;
#end
#end
import lime.app.Future;
import lime.app.Promise;

@:access(haxe.io.Bytes)
@:forward()
@:transitive
abstract Bytes(HaxeBytes) from HaxeBytes to HaxeBytes
{
	public function new(length:Int, bytesData:BytesData)
	{
		#if js
		this = new HaxeBytes(bytesData);
		this.length = length;
		#elseif hl
		this = new HaxeBytes(bytesData, length);
		#else
		this = new HaxeBytes(length, bytesData);
		#end
	}

	public static function alloc(length:Int):Bytes
	{
		#if hl
		if (length == 0) return new Bytes(0, null);
		#end
		return HaxeBytes.alloc(length);
	}

	public function compress(algorithm:CompressionAlgorithm):Bytes
	{
		return switch (algorithm)
		{
			case DEFLATE: encodeDeflate(this, true);
			case ZLIB: encodeDeflate(this, false);
			case GZIP: Gzip.encode(this, encodeDeflate(this, true));
			case LZMA:
				#if (flight >= "0.6.0" && (js || hl || cpp))
				final input = CompressionBuffers.input(this);
				CompressionBuffers.consume(#if js compressLzma(input) #else compressLzma(input, this.length) #end);
				#else
				null;
				#end
			case null: null;
		};
	}

	public function decompress(algorithm:CompressionAlgorithm):Bytes
	{
		try
		{
			return switch (algorithm)
			{
				case DEFLATE: decodeDeflate(this, true);
				case ZLIB: decodeDeflate(this, false);
				case GZIP: Gzip.decode(this);
				case LZMA:
					#if (flight >= "0.6.0" && (js || hl || cpp))
					final input = CompressionBuffers.input(this);
					CompressionBuffers.consume(#if js decompressLzma(input, 0, "Raw") #else decompressLzma(input, this.length, 0, CompressionFraming.Raw) #end);
					#else
					null;
					#end
				case null: null;
			};
		}
		catch (_:haxe.Exception)
		{
			return null;
		}
	}

	private static function encodeDeflate(bytes:HaxeBytes, raw:Bool):HaxeBytes
	{
		#if (flight >= "0.6.0" && (js || hl || cpp))
		final input = CompressionBuffers.input(bytes);
		#if js
		return CompressionBuffers.consume(raw ? compressDeflate(input) : compressDeflateZlib(input));
		#else
		return CompressionBuffers.consume(raw ? compressDeflate(input, bytes.length) : compressDeflateZlib(input, bytes.length));
		#end
		#elseif (sys || flash)
		final compressed = haxe.zip.Compress.run(bytes, 9);
		return raw ? compressed.sub(2, compressed.length - 6) : compressed;
		#else
		return null;
		#end
	}

	private static function decodeDeflate(bytes:HaxeBytes, raw:Bool):HaxeBytes
	{
		#if (flight >= "0.6.0" && (js || hl || cpp))
		final input = CompressionBuffers.input(bytes);
		#if js
		return CompressionBuffers.consume(decompressDeflate(input, 0, raw ? "Raw" : "Rfc1950"));
		#else
		final framing = raw ? CompressionFraming.Raw : CompressionFraming.Rfc1950;
		return CompressionBuffers.consume(decompressDeflate(input, bytes.length, 0, framing));
		#end
		#else
		if (!raw) return haxe.zip.Uncompress.run(bytes);
		final inflater = new haxe.zip.InflateImpl(new haxe.io.BytesInput(bytes), false, false);
		final output = new haxe.io.BytesOutput();
		final buffer = HaxeBytes.alloc(16384);
		var count:Int;
		do
		{
			count = inflater.readBytes(buffer, 0, buffer.length);
			output.writeBytes(buffer, 0, count);
		}
		while (count == buffer.length);
		return output.getBytes();
		#end
	}

	public static inline function fastGet(b:BytesData, pos:Int):Int return HaxeBytes.fastGet(b, pos);

	public static function fromBytes(bytes:HaxeBytes):Bytes
		return bytes == null ? null : new Bytes(bytes.length, bytes.getData());

	public static function fromFile(path:String):Bytes
	{
		#if sys
		try
		{
			final bytes = sys.io.File.getBytes(path);
			return bytes.length == 0 ? null : fromBytes(bytes);
		}
		catch (_:haxe.Exception) {}
		#end
		return null;
	}

	public static function loadFromBytes(bytes:HaxeBytes):Future<Bytes> return Future.withValue(fromBytes(bytes));

	public static function loadFromFile(path:String):Future<Bytes>
	{
		#if (js && html5)
		final promise = new Promise<Bytes>();
		js.Browser.window.fetch(path).then(response -> {
			if (!response.ok) throw new haxe.Exception('HTTP ${response.status}');
			return response.arrayBuffer();
		}).then(buffer -> {
			promise.complete(ofData(buffer));
			return null;
		}).catchError(error -> {
			promise.error(error);
			return null;
		});
		return promise.future;
		#elseif sys
		return new Future(() -> fromBytes(sys.io.File.getBytes(path)), true);
		#else
		return Future.withError("This target has no file transport.");
		#end
	}

	public static function ofData(b:BytesData):Bytes return fromBytes(HaxeBytes.ofData(b));
	public static function ofString(s:String):Bytes return fromBytes(HaxeBytes.ofString(s));
}
