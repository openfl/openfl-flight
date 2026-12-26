package lime._internal.flight;

import haxe.io.Bytes;

@:noCompletion class FontFamily
{
	public static function read(bytes:Bytes, length:Int):{family:String, fullName:String}
	{
		final names = table(bytes, length, "name");
		return names == null ? null : readNames(bytes, names.offset, names.length);
	}

	public static function table(bytes:Bytes, length:Int, tag:String, faceIndex:Int = 0, offset:Int = 0):{offset:Int, length:Int}
	{
		if (offset < 0 || length < 12 || length > bytes.length - offset) return null;
		var directory = 0;
		if (bytes.getString(offset, 4) == "ttcf")
		{
			final faces = readUInt32(bytes, offset + 8);
			if (faceIndex < 0 || faceIndex >= faces || faces > (length - 12) / 4) return null;
			directory = readUInt32(bytes, offset + 12 + faceIndex * 4);
			if (directory < 0 || directory > length - 12) return null;
		}

		final count = readUInt16(bytes, offset + directory + 4);
		final start = offset + directory + 12;
		if (count > (offset + length - start) / 16) return null;
		for (index in 0...count)
		{
			final record = start + index * 16;
			if (bytes.getString(record, 4) != tag) continue;
			final tableOffset = readUInt32(bytes, record + 8);
			final size = readUInt32(bytes, record + 12);
			if (tableOffset < 0 || size < 0 || tableOffset > length - size) return null;
			return {offset: offset + tableOffset, length: size};
		}
		return null;
	}

	private static function readNames(bytes:Bytes, table:Int, size:Int):{family:String, fullName:String}
	{
		if (size < 6) return null;
		final count = readUInt16(bytes, table + 2);
		final storage = readUInt16(bytes, table + 4);
		if (storage < 6 + count * 12 || storage > size) return null;

		var family:String = null;
		var familyPriority = 0;
		var fullName:String = null;
		var fullNamePriority = 0;
		for (index in 0...count)
		{
			final record = table + 6 + index * 12;
			final platform = readUInt16(bytes, record);
			final encoding = readUInt16(bytes, record + 2);
			final language = readUInt16(bytes, record + 4);
			final name = readUInt16(bytes, record + 6);
			final length = readUInt16(bytes, record + 8);
			final offset = storage + readUInt16(bytes, record + 10);
			final unicode = platform == 0 || (platform == 3 && (encoding == 1 || encoding == 10));
			if (!unicode || (name != 1 && name != 4 && name != 16) || length == 0 || (length & 1) != 0 || offset > size - length) continue;

			// Prefer the typographic family, then an English version of that name.
			final score = (name == 16 ? 3 : 1) + (platform == 3 && (language & 0x3FF) == 9 ? 1 : 0);
			if (score <= (name == 4 ? fullNamePriority : familyPriority)) continue;
			final value = readUTF16BE(bytes, table + offset, length);
			if (value == null || value == "") continue;
			if (name == 4)
			{
				fullName = value;
				fullNamePriority = score;
			}
			else
			{
				family = value;
				familyPriority = score;
			}
		}
		return {family: family, fullName: fullName};
	}

	private static function readUTF16BE(bytes:Bytes, offset:Int, length:Int):String
	{
		final end = offset + length;
		final result = new StringBuf();
		while (offset < end)
		{
			var code = readUInt16(bytes, offset);
			offset += 2;
			if (code >= 0xD800 && code <= 0xDBFF)
			{
				if (offset == end) return null;
				final trail = readUInt16(bytes, offset);
				if (trail < 0xDC00 || trail > 0xDFFF) return null;
				code = 0x10000 + ((code - 0xD800) << 10) + trail - 0xDC00;
				offset += 2;
			}
			else if (code == 0 || (code >= 0xDC00 && code <= 0xDFFF))
			{
				return null;
			}
			result.addChar(code);
		}
		return StringTools.trim(result.toString());
	}

	private static inline function readUInt16(bytes:Bytes, offset:Int):Int
	{
		return (bytes.get(offset) << 8) | bytes.get(offset + 1);
	}

	private static inline function readUInt32(bytes:Bytes, offset:Int):Int
	{
		return (readUInt16(bytes, offset) << 16) | readUInt16(bytes, offset + 2);
	}
}
