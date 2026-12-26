package lime.utils;

import haxe.io.Bytes as HaxeBytes;
import haxe.io.BytesData;
import lime._internal.flight.Gzip;
#if (flight >= "0.6.0" && (js || hl || cpp))
import lime._internal.flight.CompressionBuffers;
import flight.Compression.compressDeflate;
import flight.Compression.compressDeflateZlib;
import flight.Compression.compressLzma;
import flight.Compression.decompressLzma;
#if !js
import flight.CompressionFraming;
#end
#end
import lime.app.Future;
import lime.app.Promise;
#if ((js && html5 && flight_esm) || hl || cpp)
import lime.net.HTTPRequest;
#end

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

	public function compress(algorithm:CompressionAlgorithm #if (lime >= "8.4.0-rc.1"), level:Int = -1 #end):Bytes
	{
		#if (lime >= "8.4.0-rc.1")
		final deflateLevel = level == -1 ? #if js 6 #else 9 #end : Std.int(Math.max(0, Math.min(9, level)));
		#else
		final deflateLevel = 9;
		#end
		return switch (algorithm)
		{
			case DEFLATE: encodeDeflate(this, true, deflateLevel);
			case ZLIB: encodeDeflate(this, false, deflateLevel);
			case GZIP: Gzip.encode(this, encodeDeflate(this, true, deflateLevel), deflateLevel);
			case LZMA:
				#if (lime >= "8.4.0-rc.1" && openfl_flight_native_host && (hl || cpp))
				// The LZMA SDK at Lime's preset, as Lime compresses, where Flight's encoder has no presets
				lime._internal.flight.LzmaCompress.compress(this, level < -1 ? 0 : (level > 9 ? 9 : level));
				#elseif (flight >= "0.6.0" && (js || hl || cpp))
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
		#if (js && flight_esm && flight >= "0.6.0" && !(lime >= "8.4.0-rc.1"))
		if (algorithm == ZLIB) return decodeWebZlib(this);
		#end
		try
		{
			return switch (algorithm)
			{
				case DEFLATE: decodeDeflate(this, true);
				case ZLIB:
					#if (lime >= "8.4.0-rc.1")
					decodeZlib(this);
					#elseif openfl_flight_desktop_lime_zlib
					final bytes = CompressionBuffers.decompressLimeZlib(this);
					bytes != null && bytes.length == 0 ? #if cpp null #else Bytes.alloc(0) #end : bytes;
					#else
					decodeDeflate(this, false);
					#end
				case GZIP: Gzip.decode(this);
				case LZMA:
					#if (lime >= "8.4.0-rc.1")
					lime._internal.format.LZMADecoder.decode(this);
					#elseif (flight >= "0.6.0" && (js || hl || cpp))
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

	#if (lime >= "8.4.0-rc.1")
	private static function decodeZlib(bytes:HaxeBytes):HaxeBytes
	{
		#if (js && flight_esm && flight >= "0.6.0")
		final member = CompressionBuffers.inspectZlibMember(bytes);
		return member.status == "complete" ? CompressionBuffers.consume(member.bytes) : null;
		#elseif (openfl_flight_desktop_compression && (hl || cpp))
		return CompressionBuffers.decompressDeflate(bytes, false);
		#else
		if (bytes.length < 2 || (bytes.get(0) >>> 4) > 7) return null;
		return haxe.zip.InflateImpl.run(new haxe.io.BytesInput(bytes));
		#end
	}
	#end

	#if (js && flight_esm && flight >= "0.6.0")
	private static function decodeWebZlib(bytes:HaxeBytes):HaxeBytes
	{
		final member = CompressionBuffers.inspectZlibMember(bytes);
		final message = switch (member.status)
		{
			case "complete": return CompressionBuffers.consume(member.bytes);
			case "incomplete":
				if (bytes.length != 0) return CompressionBuffers.consume(member.bytes);
				"";
			case "headerCheck": "incorrect header check";
			case "method": "unknown compression method";
			case "windowSize": "invalid window size";
			case "dictionary": "need dictionary";
			case "checksum": "incorrect data check";
			case "blockType": "invalid block type";
			case "storedLength": "invalid stored block lengths";
			case "lengthCode": "invalid literal/length code";
			case "distanceCode": "invalid distance code";
			case "distance": "invalid distance too far back";
			case "symbolCount": "too many length or distance symbols";
			case "codeLengths": "invalid code lengths set";
			case "literalLengths": "invalid literal/lengths set";
			case "distanceLengths": "invalid distances set";
			case "lengthRepeat": "invalid bit length repeat";
			case "missingEnd": "invalid code -- missing end-of-block";
			case _: "data error";
		};
		// Lime's JavaScript backend throws the inflater's message as a string.
		js.Syntax.code("throw {0}", message);
		return null;
	}
	#end

	private static function encodeDeflate(bytes:HaxeBytes, raw:Bool, level:Int):HaxeBytes
	{
		#if (lime >= "8.4.0-rc.1" && js && flight_esm)
		return lime._internal.format.BrowserDeflate.encode(bytes, raw, level);
		#elseif (lime >= "8.4.0-rc.1" && openfl_flight_native_host && (hl || cpp))
		// zlib-ng, as Lime compresses, where HashLink's haxe.zip.Compress would need its fmt library
		return lime._internal.flight.ZlibDeflate.deflate(bytes, level, raw);
		#elseif (lime >= "8.4.0-rc.1" && sys)
		final compressed = haxe.zip.Compress.run(bytes, level);
		return raw ? compressed.sub(2, compressed.length - 6) : compressed;
		#elseif (flight >= "0.6.0" && (js || hl || cpp))
		final input = CompressionBuffers.input(bytes);
		#if js
		return CompressionBuffers.consume(raw ? compressDeflate(input) : compressDeflateZlib(input));
		#else
		return CompressionBuffers.consume(raw ? compressDeflate(input, bytes.length) : compressDeflateZlib(input, bytes.length));
		#end
		#elseif (sys || flash)
		final compressed = haxe.zip.Compress.run(bytes, level);
		return raw ? compressed.sub(2, compressed.length - 6) : compressed;
		#else
		return null;
		#end
	}

	private static function decodeDeflate(bytes:HaxeBytes, raw:Bool):HaxeBytes
	{
		#if (flight >= "0.6.0" && (js || hl || cpp))
		return CompressionBuffers.decompressDeflate(bytes, raw);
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

	public static function fromBytes(bytes:haxe.io.Bytes):Bytes
		return bytes == null ? null : new Bytes(bytes.length, bytes.getData());

	public static function fromFile(path:String):Bytes
	{
		#if sys
		try
		{
			final bytes = sys.io.File.getBytes(path);
			// Lime 8.4 reads an empty file as empty Bytes, and null only for a file it can't read; 8.3.2 gave null
			return #if (lime >= "8.4.0-rc.1") fromBytes(bytes) #else bytes.length == 0 ? null : fromBytes(bytes) #end;
		}
		catch (_:haxe.Exception) {}
		#end
		return null;
	}

	public static function loadFromBytes(bytes:haxe.io.Bytes):Future<Bytes> return Future.withValue(fromBytes(bytes));

	public static function loadFromFile(path:String):Future<Bytes>
	{
		if (path == null) return cast Future.withError("The URI must not be null");
		#if (js && html5 && flight_esm)
		return new HTTPRequest<Bytes>().load(path);
		#elseif (js && html5)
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
		#if (hl || cpp)
		if (~/^https?:\/\//i.match(path)) return new HTTPRequest<Bytes>().load(path);
		#end
		final separator = path.indexOf("?");
		var localPath = separator < 0 ? path : path.substring(0, separator);
		#if !windows
		if (StringTools.startsWith(localPath, "~/")) localPath = haxe.io.Path.join([lime._internal.flight.SystemPaths.specialDirectory(), localPath.substr(2)]);
		#end
		final promise = new Promise<Bytes>();
		new Future(() -> fromFile(localPath), true).onComplete(bytes -> {
			if (bytes == null)
			{
				promise.error("Cannot load file: " + localPath);
				return;
			}
			promise.progress(bytes.length, bytes.length);
			promise.complete(bytes);
		}).onError(promise.error);
		return promise.future;
		#else
		return cast Future.withError("This target has no file transport.");
		#end
	}

	public static function ofData(b:BytesData):Bytes return fromBytes(HaxeBytes.ofData(b));
	public static function ofString(s:String):Bytes return fromBytes(HaxeBytes.ofString(s));

	#if (lime_cffi && (hl || cpp) && !macro)
	public static function __fromNativePointer(data:Dynamic, length:Int):Bytes
	{
		final result = alloc(length);
		if (data == null || length == 0) return result;
		final backing = Std.downcast(data, lime.utils.BytePointer.BytePointerData);
		if (backing != null && backing.bytes != null)
		{
			result.blit(0, backing.bytes, backing.offset, length);
			return result;
		}

		final address:Float = backing == null ? data : DataPointer.externalAddress(backing);
		if (address == 0) return result;
		#if hl
		final pointer = hl.Bytes.fromAddress(haxe.Int64.fromFloat(address));
		result.getData().bytes.blit(0, pointer, 0, length);
		#else
		final destination = cpp.Pointer.ofArray(result.getData()).raw;
		untyped __cpp__("memcpy({0}, reinterpret_cast<const void *>(static_cast<uintptr_t>({1})), {2})", destination, address, length);
		#end
		return result;
	}
	#end
}
