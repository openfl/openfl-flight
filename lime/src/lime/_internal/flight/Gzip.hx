package lime._internal.flight;

import haxe.crypto.Crc32;
import haxe.io.Bytes;
import haxe.io.BytesInput;
import haxe.io.BytesOutput;
import haxe.zip.InflateImpl;

/** Adds or reads the RFC 1952 wrapper around raw DEFLATE. **/
@:noCompletion
class Gzip
{
	public static function encode(bytes:Bytes, compressed:Bytes, level:Int = 9):Bytes
	{
		if (compressed == null) return null;
		final output = new BytesOutput();
		output.write(Bytes.ofHex("1f8b080000000000"));
		output.writeByte(level == 9 ? 2 : level < 2 ? 4 : 0);
		output.writeByte(255);
		output.write(compressed);
		output.writeInt32(Crc32.make(bytes));
		output.writeInt32(bytes.length);
		return output.getBytes();
	}

	public static function decode(bytes:Bytes):Bytes
	{
		if (bytes.length < 18) return null;
		final input = new BytesInput(bytes);
		final output = new BytesOutput();
		final buffer = Bytes.alloc(16384);
		do
		{
			final start = input.position;
			if (input.readUInt16() != 0x8b1f || input.readByte() != 8) return null;
			final flags = input.readByte();
			if ((flags & 0xe0) != 0) return null;
			input.position += 6;
			if ((flags & 4) != 0)
			{
				final extraLength = input.readUInt16();
				input.position += extraLength;
			}
			if ((flags & 8) != 0) skipCString(input);
			if ((flags & 16) != 0) skipCString(input);
			if ((flags & 2) != 0)
			{
				final expected = Crc32.make(bytes.sub(start, input.position - start)) & 0xffff;
				if (input.readUInt16() != expected) return null;
			}

			final inflater = new InflateImpl(input, false, false);
			final crc = new Crc32();
			var size = 0;
			var count:Int;
			do
			{
				count = inflater.readBytes(buffer, 0, buffer.length);
				crc.update(buffer, 0, count);
				output.writeBytes(buffer, 0, count);
				size += count;
			}
			while (count == buffer.length);
			if (input.readInt32() != crc.get() || input.readInt32() != size) return null;
			#if (lime >= "8.4.0-rc.1")
			while (input.position < bytes.length && bytes.get(input.position) == 0) input.position++;
			if (bytes.length - input.position < 18 || bytes.get(input.position) != 0x1f || bytes.get(input.position + 1) != 0x8b) break;
			#elseif sys
			break;
			#else
			while (input.position < bytes.length && bytes.get(input.position) == 0) input.position++;
			#end
		}
		while (input.position < bytes.length);
		return output.getBytes();
	}

	private static function skipCString(input:BytesInput):Void
	{
		while (input.readByte() != 0) {}
	}
}
