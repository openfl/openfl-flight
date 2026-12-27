package lime.text.harfbuzz;

#if (!lime_doc_gen || lime_harfbuzz)
import lime.system.CFFIPointer;
import lime.utils.DataPointer;
#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
import lime._internal.flight.CairoImageContext.NativeHarfBuzzFont;
import haxe.io.Bytes;
import lime.system.CFFIPointer.ManagedHandle;
import lime.system.Endian;
import lime.system.System;
import lime.utils.BytePointer.BytePointerData;
#end

abstract HBBuffer(CFFIPointer) from CFFIPointer to CFFIPointer
{
	public var allocationSuccessful(get, never):Bool;
	public var clusterLevel(get, set):HBBufferClusterLevel;
	public var contentType(get, set):HBBufferContentType;
	public var direction(get, set):HBDirection;
	public var flags(get, set):Int;
	public var language(get, set):HBLanguage;
	public var length(get, set):Int;
	public var replacementCodepoint(get, set):Int;
	public var script(get, set):HBScript;
	public var segmentProperties(get, set):HBSegmentProperties;

	public function new()
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		this = new CFFIPointer(new BufferState());
		#else
		this = null;
		#end
	}

	public function add(codepoint:Int, cluster:Int):Void
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		state().add(codepoint, cluster);
		#end
	}

	public function addString(text:String, itemOffset:Int, itemLength:Int):Void
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		if (text != null) state().addString(text, itemOffset, itemLength);
		#end
	}

	public function addCodepoints(text:DataPointer, textLength:Int, itemOffset:Int, itemLength:Int):Void
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		state().addUnits(text, textLength, itemOffset, itemLength, 4, false);
		#end
	}

	public function addUTF8(text:String, itemOffset:Int, itemLength:Int):Void
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		if (text != null) state().addUTF8(text, itemOffset, itemLength);
		#end
	}

	public function addUTF16(text:DataPointer, textLength:Int, itemOffset:Int, itemLength:Int):Void
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		state().addUnits(text, textLength, itemOffset, itemLength, 2, true);
		#end
	}

	public function addUTF32(text:DataPointer, textLength:Int, itemOffset:Int, itemLength:Int):Void
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		state().addUnits(text, textLength, itemOffset, itemLength, 4, true);
		#end
	}

	public function clearContents():Void
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		state().clear();
		#end
	}

	public function getGlyphInfo():Array<HBGlyphInfo>
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		return state().readInfo();
		#else
		return null;
		#end
	}

	public function getGlyphPositions():Array<HBGlyphPosition>
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		return state().readPositions();
		#else
		return null;
		#end
	}

	public function guessSegmentProperties():Void
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		state().guessSegmentProperties();
		#end
	}

	public function normalizeGlyphs():Void
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		state().normalizeGlyphs();
		#end
	}

	public function preallocate(size:Int):Bool
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		return state().reserve(size);
		#else
		return false;
		#end
	}

	public function reset():Void
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		state().reset();
		#end
	}

	#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
	@:allow(lime.text.harfbuzz.HB)
	private function shape(font:NativeHarfBuzzFont, ?features:Bytes):Void
	{
		final buffer = state();
		if (buffer.glyphs.length == 0 || buffer.contentType == GLYPHS) return;
		final items = Bytes.alloc(buffer.glyphs.length * 8);
		for (i in 0...buffer.glyphs.length)
		{
			final glyph = buffer.glyphs[i];
			items.setInt32(i * 8, glyph.codepoint);
			items.setInt32(i * 8 + 4, glyph.cluster);
		}
		final result = font.shape(items, buffer.direction, buffer.script, buffer.language?.toString(), buffer.clusterLevel, buffer.flags,
			buffer.replacementCodepoint, features);
		if (result == null)
		{
			buffer.allocated = false;
			return;
		}
		buffer.glyphs.resize(0);
		for (i in 0...Std.int(result.length / 28))
		{
			final offset = i * 28;
			final glyph = new BufferGlyph(result.getInt32(offset), result.getInt32(offset + 8));
			glyph.mask = result.getInt32(offset + 4);
			glyph.xAdvance = result.getInt32(offset + 12);
			glyph.yAdvance = result.getInt32(offset + 16);
			glyph.xOffset = result.getInt32(offset + 20);
			glyph.yOffset = result.getInt32(offset + 24);
			buffer.glyphs.push(glyph);
		}
		buffer.contentType = GLYPHS;
	}
	#end

	public function reverse():Void
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		state().glyphs.reverse();
		#end
	}

	public function reverseClusters():Void
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		state().reverseClusters();
		#end
	}

	// Get & Set Methods
	@:noCompletion private inline function get_allocationSuccessful():Bool
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		return state().allocated;
		#else
		return false;
		#end
	}

	@:noCompletion private inline function get_clusterLevel():HBBufferClusterLevel
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		return state().clusterLevel;
		#else
		return 0;
		#end
	}

	@:noCompletion private inline function set_clusterLevel(value:HBBufferClusterLevel):HBBufferClusterLevel
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		state().clusterLevel = value;
		#end
		return value;
	}

	@:noCompletion private inline function get_contentType():HBBufferContentType
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		return state().contentType;
		#else
		return 0;
		#end
	}

	@:noCompletion private inline function set_contentType(value:HBBufferContentType):HBBufferContentType
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		state().contentType = value;
		#end
		return value;
	}

	@:noCompletion private inline function get_direction():HBDirection
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		return state().direction;
		#else
		return 0;
		#end
	}

	@:noCompletion private inline function set_direction(value:HBDirection):HBDirection
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		state().direction = value;
		#end
		return value;
	}

	@:noCompletion private inline function get_flags():Int
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		return state().flags;
		#else
		return 0;
		#end
	}

	@:noCompletion private inline function set_flags(value:Int):Int
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		state().flags = value;
		#end
		return value;
	}

	@:noCompletion private inline function get_language():HBLanguage
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		return state().language;
		#else
		return null;
		#end
	}

	@:noCompletion private inline function set_language(value:HBLanguage):HBLanguage
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		state().language = value;
		#end
		return value;
	}

	@:noCompletion private inline function get_length():Int
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		return state().glyphs.length;
		#else
		return 0;
		#end
	}

	@:noCompletion private inline function set_length(value:Int):Int
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		state().resize(value);
		#end
		return value;
	}

	@:noCompletion private inline function get_replacementCodepoint():Int
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		return state().replacementCodepoint;
		#else
		return 0;
		#end
	}

	@:noCompletion private inline function set_replacementCodepoint(value:Int):Int
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		state().replacementCodepoint = value;
		#end
		return value;
	}

	@:noCompletion private inline function get_script():HBScript
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		return state().script;
		#else
		return cast 0;
		#end
	}

	@:noCompletion private inline function set_script(value:HBScript):HBScript
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		state().script = value;
		#end
		return value;
	}

	@:noCompletion private inline function get_segmentProperties():HBSegmentProperties
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		// hb_buffer_get_segment_properties: a copy of the buffer's direction, script and language
		final properties = new HBSegmentProperties();
		@:privateAccess properties.__direction = state().direction;
		@:privateAccess properties.__script = state().script;
		@:privateAccess properties.__language = state().language;
		return properties;
		#else
		return null;
		#end
	}

	@:noCompletion private inline function set_segmentProperties(value:HBSegmentProperties):HBSegmentProperties
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		// null sets the defaults, as HarfBuzz would read null as properties
		final properties = value != null ? value : new HBSegmentProperties();
		state().direction = @:privateAccess properties.__direction;
		state().script = @:privateAccess properties.__script;
		state().language = @:privateAccess properties.__language;
		#end
		return value;
	}

	#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
	private inline function state():BufferState
	{
		return cast this;
	}
	#end
}

#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
private class BufferGlyph
{
	public final codepoint:Int;
	public final cluster:Int;
	public var mask:Int = 0;
	public var xAdvance:Int = 0;
	public var yAdvance:Int = 0;
	public var xOffset:Int = 0;
	public var yOffset:Int = 0;

	public function new(codepoint:Int, cluster:Int)
	{
		this.codepoint = codepoint;
		this.cluster = cluster;
	}
}

private class BufferState extends ManagedHandle
{
	public final glyphs:Array<BufferGlyph> = [];
	public var allocated = true;
	public var clusterLevel:HBBufferClusterLevel = DEFAULT;
	public var contentType:HBBufferContentType = INVALID;
	public var direction:HBDirection = INVALID;
	public var flags = 0;
	public var language:HBLanguage;
	public var replacementCodepoint = 0xFFFD;
	public var script:HBScript = INVALID;

	public function add(codepoint:Int, cluster:Int):Void
	{
		glyphs.push(new BufferGlyph(codepoint, cluster));
	}

	public function clear():Void
	{
		glyphs.resize(0);
		allocated = true;
		contentType = INVALID;
		direction = INVALID;
		language = null;
		script = INVALID;
	}

	public function reset():Void
	{
		clear();
		clusterLevel = DEFAULT;
		flags = 0;
		replacementCodepoint = 0xFFFD;
	}

	public function resize(size:Int):Void
	{
		if (size < 0)
		{
			allocated = false;
			return;
		}
		if (size < glyphs.length) glyphs.resize(size);
		else if (reserve(size))
		{
			for (_ in glyphs.length...size) add(0, 0);
		}
	}

	public function reserve(size:Int):Bool
	{
		if (size < 0)
		{
			allocated = false;
			return false;
		}
		final length = glyphs.length;
		if (size > length)
		{
			try
			{
				glyphs.resize(size);
				glyphs.resize(length);
			}
			catch (_:Dynamic)
			{
				allocated = false;
			}
		}
		return allocated;
	}

	private static function endOfItem(total:Int, offset:Int, length:Int):Int
	{
		return length < 0 || length > total - offset ? total : offset + length;
	}

	public function addString(text:String, itemOffset:Int, itemLength:Int):Void
	{
		contentType = UNICODE;
		if (text == null || itemOffset < 0 || itemOffset >= text.length) return;
		addUTF16Units(index -> text.charCodeAt(index), itemOffset, endOfItem(text.length, itemOffset, itemLength));
	}

	public function addUTF8(text:String, itemOffset:Int, itemLength:Int):Void
	{
		contentType = UNICODE;
		if (text == null || itemOffset < 0) return;
		final data = Bytes.ofString(text);
		final end = endOfItem(data.length, itemOffset, itemLength);
		var index = itemOffset;
		while (index < end)
		{
			final cluster = index;
			final lead = data.get(index++);
			if (lead < 0x80)
			{
				add(lead, cluster);
				continue;
			}
			final extra = if (lead >= 0xC2 && lead <= 0xDF) 1 else if (lead >= 0xE0 && lead <= 0xEF) 2
				else if (lead >= 0xF0 && lead <= 0xF4) 3 else 0;
			if (extra == 0 || extra > end - index)
			{
				add(replacementCodepoint, cluster);
				continue;
			}
			final first = data.get(index);
			if (lead == 0xE0 && first < 0xA0 || lead == 0xED && first >= 0xA0 || lead == 0xF0 && first < 0x90 || lead == 0xF4 && first >= 0x90)
			{
				add(replacementCodepoint, cluster);
				continue;
			}
			var codepoint = lead & (0x7F >> (extra + 1));
			var consumed = 0;
			for (offset in 0...extra)
			{
				final unit = data.get(index + offset);
				if ((unit & 0xC0) != 0x80) break;
				codepoint = (codepoint << 6) | (unit & 0x3F);
				consumed++;
			}
			if (consumed == extra)
			{
				add(codepoint, cluster);
				index += extra;
			}
			else add(replacementCodepoint, cluster);
		}
	}

	public function addUnits(pointer:DataPointer, textLength:Int, itemOffset:Int, itemLength:Int, stride:Int, validate:Bool):Void
	{
		contentType = UNICODE;
		final data:BytePointerData = cast pointer;
		if (data == null || data.bytes == null || data.offset < 0 || itemOffset < 0 || data.offset > data.bytes.length) return;
		final available = Std.int((data.bytes.length - data.offset) / stride);
		final littleEndian = System.endianness == Endian.LITTLE_ENDIAN;
		function unit(index:Int):Int
		{
			final at = data.offset + index * stride;
			if (littleEndian) return stride == 2 ? data.bytes.getUInt16(at) : data.bytes.getInt32(at);
			var value = 0;
			for (byte in 0...stride) value = (value << 8) | data.bytes.get(at + byte);
			return value;
		}
		var total = textLength < 0 || textLength > available ? available : textLength;
		if (textLength < 0)
		{
			for (index in 0...total)
			{
				if (unit(index) != 0) continue;
				total = index;
				break;
			}
		}
		final end = endOfItem(total, itemOffset, itemLength);
		if (stride == 2) addUTF16Units(unit, itemOffset, end);
		else
		{
			for (index in itemOffset...end)
			{
				final value = unit(index);
				final invalid = value < 0 || value > 0x10FFFF || (value >= 0xD800 && value <= 0xDFFF);
				add(validate && invalid ? replacementCodepoint : value, index);
			}
		}
	}

	private function addUTF16Units(unit:Int->Int, start:Int, end:Int):Void
	{
		var index = start;
		while (index < end)
		{
			final cluster = index;
			final high = unit(index++);
			if (high < 0xD800 || high > 0xDFFF)
			{
				add(high, cluster);
				continue;
			}
			if (high < 0xDC00 && index < end)
			{
				final low = unit(index);
				if (low >= 0xDC00 && low <= 0xDFFF)
				{
					add(0x10000 + ((high - 0xD800) << 10) + low - 0xDC00, cluster);
					index++;
					continue;
				}
			}
			add(replacementCodepoint, cluster);
		}
	}

	public function readInfo():Array<HBGlyphInfo>
	{
		if (glyphs.length == 0) return null;
		return [for (glyph in glyphs)
			{
				final info = new HBGlyphInfo();
				info.codepoint = glyph.codepoint;
				info.mask = glyph.mask;
				info.cluster = glyph.cluster;
				info;
			}];
	}

	public function readPositions():Array<HBGlyphPosition>
	{
		if (glyphs.length == 0) return null;
		return [for (glyph in glyphs)
			{
				final position = new HBGlyphPosition();
				position.xAdvance = glyph.xAdvance;
				position.yAdvance = glyph.yAdvance;
				position.xOffset = glyph.xOffset;
				position.yOffset = glyph.yOffset;
				position;
			}];
	}

	public function guessSegmentProperties():Void
	{
		if (script == INVALID)
		{
			for (glyph in glyphs)
			{
				final guessed = ScriptPatterns.find(glyph.codepoint);
				if (guessed == HBScript.INVALID) continue;
				script = guessed;
				break;
			}
		}
		if (direction == INVALID) direction = ScriptPatterns.direction(script);
		if (language == null) language = new HBLanguage();
	}

	public function reverseClusters():Void
	{
		glyphs.reverse();
		var start = 0;
		while (start < glyphs.length)
		{
			final end = endOfCluster(start);
			var left = start;
			var right = end - 1;
			while (left < right)
			{
				final saved = glyphs[left];
				glyphs[left++] = glyphs[right];
				glyphs[right--] = saved;
			}
			start = end;
		}
	}

	public function normalizeGlyphs():Void
	{
		if (contentType != GLYPHS) return;
		final backwards = direction == RTL || direction == BTT;
		var start = 0;
		while (start < glyphs.length)
		{
			final end = endOfCluster(start);
			normalizeCluster(start, end, backwards);
			start = end;
		}
	}

	private function normalizeCluster(start:Int, end:Int, backwards:Bool):Void
	{
		if (end - start < 2) return;
		final anchor = glyphs[backwards ? end - 1 : start];
		var advanceX = 0;
		var advanceY = 0;
		for (index in start...end)
		{
			final glyph = glyphs[index];
			glyph.xOffset += advanceX;
			glyph.yOffset += advanceY;
			advanceX += glyph.xAdvance;
			advanceY += glyph.yAdvance;
			glyph.xAdvance = 0;
			glyph.yAdvance = 0;
		}
		anchor.xAdvance = advanceX;
		anchor.yAdvance = advanceY;
		final firstSorted = backwards ? start : start + 1;
		final endSorted = backwards ? end - 1 : end;
		final sorted = glyphs.slice(firstSorted, endSorted);
		haxe.ds.ArraySort.sort(sorted, (left, right) -> Reflect.compare((right.codepoint : UInt), (left.codepoint : UInt)));
		for (index in 0...sorted.length) glyphs[firstSorted + index] = sorted[index];

		advanceX = 0;
		advanceY = 0;
		for (index in start...end)
		{
			final glyph = glyphs[index];
			glyph.xOffset -= advanceX;
			glyph.yOffset -= advanceY;
			advanceX += glyph.xAdvance;
			advanceY += glyph.yAdvance;
		}
	}

	private function endOfCluster(start:Int):Int
	{
		final cluster = glyphs[start].cluster;
		var end = start + 1;
		while (end < glyphs.length && glyphs[end].cluster == cluster) end++;
		return end;
	}
}

private class ScriptPatterns
{
	// Short ISO 15924 names represented by Lime's HBScript constants.
	private static final tags = (
		"Adlm Aghb Ahom Arab Armi Armn Avst Bali Bamu Bass Batk Beng Bhks Bopo Brah Brai Bugi Buhd Cakm Cans " +
		"Cari Cham Cher Copt Cprt Cyrl Deva Dogr Dsrt Dupl Egyp Elba Ethi Geor Glag Gong Gonm Goth Gran Grek " +
		"Gujr Guru Hang Hani Hano Hatr Hebr Hira Hluw Hmng Hung Ital Java Kali Kana Khar Khmr Khoj Knda Kthi " +
		"Lana Laoo Latn Lepc Limb Lina Linb Lisu Lyci Lydi Mahj Maka Mand Mani Marc Medf Mend Merc Mero Mlym " +
		"Modi Mong Mroo Mtei Mult Mymr Narb Nbat Newa Nkoo Nshu Ogam Olck Orkh Orya Osge Osma Palm Pauc Perm " +
		"Phag Phli Phlp Phnx Plrd Prti Rjng Rohg Runr Samr Sarb Saur Sgnw Shaw Shrd Sidd Sind Sinh Sogd Sogo " +
		"Sora Soyo Sund Sylo Syrc Tagb Takr Tale Talu Taml Tang Tavt Telu Tfng Tglg Thaa Thai Tibt Tirh Ugar " +
		"Vaii Wara Xpeo Xsux Yiii Zanb"
	).split(" ");
	private static final tests = new sys.thread.Tls<{neutral:EReg, scripts:Array<{script:HBScript, test:EReg}>}>();

	private static function compile():Array<{script:HBScript, test:EReg}>
	{
		final result:Array<{script:HBScript, test:EReg}> = [];
		for (tag in tags)
		{
			final test = try new EReg("^\\p{" + tag + "}$", "u") catch (_:Dynamic) continue;
			final script:HBScript = (tag.charCodeAt(0) << 24) | (tag.charCodeAt(1) << 16) | (tag.charCodeAt(2) << 8) | tag.charCodeAt(3);
			result.push({script: script, test: test});
		}
		return result;
	}

	public static function find(codepoint:Int):HBScript
	{
		if (codepoint < 0 || codepoint > 0x10FFFF || (codepoint >= 0xD800 && codepoint <= 0xDFFF)) return INVALID;
		final text = String.fromCharCode(codepoint);
		var rules = tests.value;
		if (rules == null)
		{
			rules = {neutral: new EReg("^[\\p{Zyyy}\\p{Zinh}\\p{Zzzz}]$", "u"), scripts: compile()};
			tests.value = rules;
		}
		if (rules.neutral.match(text)) return INVALID;
		for (entry in rules.scripts)
		{
			if (entry.test.match(text)) return entry.script;
		}
		return INVALID;
	}

	public static function direction(script:HBScript):HBDirection
	{
		return switch (script)
		{
			case HBScript.ARABIC | HBScript.HEBREW | HBScript.SYRIAC | HBScript.THAANA | HBScript.CYPRIOT |
				HBScript.KHAROSHTHI | HBScript.PHOENICIAN | HBScript.NKO | HBScript.LYDIAN |
				HBScript.AVESTAN | HBScript.IMPERIAL_ARAMAIC | HBScript.INSCRIPTIONAL_PAHLAVI |
				HBScript.INSCRIPTIONAL_PARTHIAN | HBScript.OLD_SOUTH_ARABIAN | HBScript.OLD_TURKIC |
				HBScript.SAMARITAN | HBScript.MANDAIC | HBScript.MEROITIC_CURSIVE |
				HBScript.MEROITIC_HIEROGLYPHS | HBScript.MANICHAEAN | HBScript.MENDE_KIKAKUI |
				HBScript.NABATAEAN | HBScript.OLD_NORTH_ARABIAN | HBScript.PALMYRENE |
				HBScript.PSALTER_PAHLAVI | HBScript.HATRAN | HBScript.ADLAM | HBScript.HANIFI_ROHINGYA |
				HBScript.OLD_SOGDIAN | HBScript.SOGDIAN:
				RTL;
			default: LTR;
		};
	}
}
#end
#end
