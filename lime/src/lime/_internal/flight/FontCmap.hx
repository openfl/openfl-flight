package lime._internal.flight;

import haxe.io.Bytes;

/** The encoded character-to-glyph map from an SFNT font. **/
@:noCompletion
class FontCmap
{
	private final mapping:Bytes;
	private final format:Int;
	private final symbol:Bool;

	private function new(mapping:Bytes, format:Int, symbol:Bool)
	{
		this.mapping = mapping;
		this.format = format;
		this.symbol = symbol;
	}

	public static function read(font:Bytes):FontCmap
	{
		final table = FontFamily.table(font, font.length, "cmap");
		if (table == null || table.length < 4) return null;
		final count = uint16(font, table.offset + 2);
		if (count > (table.length - 4) / 8) return null;
		var chosen = 0;
		var best:FontCmap = null;
		for (index in 0...count)
		{
			final record = table.offset + 4 + index * 8;
			final platform = uint16(font, record);
			final encoding = uint16(font, record + 2);
			if (platform != 0 && (platform != 3 || (encoding != 0 && encoding != 1 && encoding != 10))) continue;
			final offset = uint32(font, record + 4);
			if (offset < 0 || offset > table.length - 6) continue;
			final start = table.offset + offset;
			final format = uint16(font, start);
			final length = switch (format)
			{
				case 0, 2, 4, 6: uint16(font, start + 2);
				case 10, 12, 13 if (offset <= table.length - 8): uint32(font, start + 4);
				default: 0;
			};
			if (length <= 0 || length > table.length - offset) continue;
			final symbol = platform == 3 && encoding == 0;
			final priority = symbol ? 1 : (format >= 8 ? 4 : 2) + (platform == 3 ? 1 : 0);
			if (priority < chosen) continue;
			best = new FontCmap(font.sub(start, length), format, symbol);
			chosen = priority;
		}
		return best;
	}

	public function glyph(code:Int):Int
	{
		final glyph = find(code);
		return glyph == 0 && symbol && code < 256 ? find(code + 0xf000) : glyph;
	}

	private function find(code:Int):Int
	{
		return switch (format)
		{
			case 0: code < 256 && 6 + code < mapping.length ? mapping.get(6 + code) : 0;
			case 2: code < 65536 ? subheaderGlyph(code) : 0;
			case 4: code < 65536 ? segmentedGlyph(code) : 0;
			case 6 if (mapping.length >= 10): trimmedGlyph(code, uint16(mapping, 6), uint16(mapping, 8), 10);
			case 10 if (mapping.length >= 20): trimmedGlyph(code, uint32(mapping, 12), uint32(mapping, 16), 20);
			case 12, 13: groupedGlyph(code, 12, 16);
			default: 0;
		};
	}

	private function trimmedGlyph(code:Int, first:Int, count:Int, start:Int):Int
	{
		final index = code - first;
		if (count > (mapping.length - start) / 2 || index < 0 || index >= count) return 0;
		return uint16(mapping, start + index * 2);
	}

	private function subheaderGlyph(code:Int):Int
	{
		if (mapping.length < 526) return 0;
		final key = uint16(mapping, 6 + (code < 256 ? code : code >> 8) * 2);
		if ((code < 256) != (key == 0) || (key & 7) != 0) return 0;
		final header = 518 + key;
		if (header > mapping.length - 8) return 0;
		final index = (code & 0xff) - uint16(mapping, header);
		if (index < 0 || index >= uint16(mapping, header + 2)) return 0;
		final address = header + 6 + uint16(mapping, header + 6) + index * 2;
		if (address > mapping.length - 2) return 0;
		final glyph = uint16(mapping, address);
		return glyph == 0 ? 0 : (glyph + uint16(mapping, header + 4)) & 0xffff;
	}

	private function segmentedGlyph(code:Int):Int
	{
		if (mapping.length < 16) return 0;
		final count = uint16(mapping, 6) >> 1;
		if (count > (mapping.length - 16) / 8) return 0;
		final startCodes = 16 + count * 2;
		final deltas = startCodes + count * 2;
		final offsets = deltas + count * 2;
		var low = 0;
		var high = count;
		while (low < high)
		{
			final mid = (low + high) >> 1;
			final end = uint16(mapping, 14 + mid * 2);
			if (code > end) low = mid + 1 else high = mid;
		}
		if (low == count) return 0;
		final slot = low * 2;
		final start = uint16(mapping, startCodes + slot);
		if (code < start) return 0;
		final delta = uint16(mapping, deltas + slot);
		final offset = uint16(mapping, offsets + slot);
		if (offset == 0) return (code + delta) & 0xffff;
		final address = offsets + slot + offset + (code - start) * 2;
		if (address > mapping.length - 2) return 0;
		final glyph = uint16(mapping, address);
		return glyph == 0 ? 0 : (glyph + delta) & 0xffff;
	}

	private function groupedGlyph(code:Int, countOffset:Int, firstGroup:Int):Int
	{
		if (mapping.length < firstGroup) return 0;
		var low = 0;
		var high = uint32(mapping, countOffset);
		if (high < 0 || high > (mapping.length - firstGroup) / 12) return 0;
		while (low < high)
		{
			final middle = (low + high) >> 1;
			final address = firstGroup + middle * 12;
			final first = uint32(mapping, address);
			final last = uint32(mapping, address + 4);
			if (code < first) high = middle;
			else if (code > last) low = middle + 1;
			else return uint32(mapping, address + 8) + (format == 13 ? 0 : code - first);
		}
		return 0;
	}

	private static inline function uint16(data:Bytes, offset:Int):Int
	{
		return (data.get(offset) << 8) | data.get(offset + 1);
	}

	private static inline function uint32(data:Bytes, offset:Int):Int
	{
		return (uint16(data, offset) << 16) | uint16(data, offset + 2);
	}
}
