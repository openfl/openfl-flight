import lime.math.Vector2;
import lime.text.Font;
import lime.text.harfbuzz.HB;
import lime.text.harfbuzz.HBBlob;
import lime.text.harfbuzz.HBBuffer;
import lime.text.harfbuzz.HBBufferContentType;
import lime.text.harfbuzz.HBDirection;
import lime.text.harfbuzz.HBFace;
import lime.text.harfbuzz.HBFont;
import lime.text.harfbuzz.HBFTFont;
import lime.text.harfbuzz.HBMemoryMode;
import lime.utils.DataPointer;

class LimeHarfBuzzFontProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		#if (lime_cffi && lime_harfbuzz && (hl || cpp))
		final bytes = haxe.Resource.getBytes("harfbuzz-font");
		if (bytes == null) throw "Use openfl/assets/fonts/NotoSerif-Regular.ttf as the harfbuzz-font resource.";
		final blob = new HBBlob(DataPointer.fromBytes(bytes), bytes.length, HBMemoryMode.DUPLICATE);
		final face = new HBFace(blob, 0);
		final font = new HBFont(face);
		require(face.immutable && face.upem == 1000, "font makes its face immutable");
		require(HBFont.empty.immutable && !font.immutable, "empty and regular font mutability");
		require(font.glyphFromString("gid3") == 3 && font.glyphToString(3) == "space", "glyph names");
		requireScale(font, 1000, 1000, "font scale");
		font.ppem = new Vector2(20, 30);
		requireScale(font, 1000, 1000, "pinned ppem getter reads scale", true);
		#if (cpp && harness_capture)
		final raw:Dynamic = @:privateAccess lime._internal.backend.native.NativeCFFI.lime_hb_font_get_glyph_advance_for_direction(font, 82, HBDirection.LTR);
		final advance = readVector(raw);
		#else
		final advance = font.getGlyphAdvanceForDirection(82, HBDirection.LTR);
		#end
		require(advance.x == 577 && advance.y == 0, "horizontal glyph advance");
		assertOffice(font, [577, 1002, 492, 535]);

		final subFont = font.createSubFont();
		subFont.scale = new Vector2(2000, 900);
		requireScale(subFont, 2000, 900, "independent subfont scale");
		requireScale(font, 1000, 1000, "parent scale remains stable");
		assertOffice(subFont, [1154, 2004, 984, 1070]);
		subFont.makeImmutable();
		subFont.scale = new Vector2(900, 900);
		require(subFont.immutable, "subfont immutability");
		requireScale(subFont, 2000, 900, "immutable subfont has stable scale");

		final rtl = new HBBuffer();
		rtl.add(0x61, 5);
		rtl.add(0x62, 12);
		rtl.add(0x63, 21);
		rtl.contentType = HBBufferContentType.UNICODE;
		rtl.direction = HBDirection.RTL;
		rtl.guessSegmentProperties();
		HB.shape(font, rtl);
		require([for (glyph in rtl.getGlyphInfo()) glyph.cluster].join(",") == "21,12,5", "arbitrary RTL clusters");

		final input = Font.fromBytes(bytes);
		final freetype = new HBFTFont(input);
		require(freetype.loadFlags == 2, "initial FreeType load flags");
		assertOffice(freetype, [0, 0, 0, 0]);
		freetype.loadFlags = 0;
		require(freetype.loadFlags == 0 && freetype.glyphToString(3) == "space", "FreeType options and glyph name");
		trace("PASS Lime HarfBuzz font, subfont and shaping API");
		#else
		final font = new HBFont(HBFace.empty);
		final freetype = new HBFTFont(new Font());
		final buffer = new HBBuffer();
		HB.shape(font, buffer);
		require(font.scale == null && font.glyphFromString("gid3") == 0 && !font.immutable && font.createSubFont() == null, "disabled font");
		require(freetype.loadFlags == 0 && buffer.getGlyphInfo() == null, "disabled FreeType and shaping");
		#if js
		js.Browser.document.body.dataset.flightApp = "pass";
		#else
		trace("PASS Lime HarfBuzz font disabled API");
		#end
		#end
	}

	#if (lime_cffi && lime_harfbuzz && (hl || cpp))
	private static function requireScale(font:HBFont, x:Int, y:Int, label:String, ppem:Bool = false):Void
	{
		#if (cpp && harness_capture)
		// The pinned hxcpp wrapper casts the CFFI record to a Vector2 object and yields null.
		final raw:Dynamic = ppem ? @:privateAccess lime._internal.backend.native.NativeCFFI.lime_hb_font_get_ppem(font)
			: @:privateAccess lime._internal.backend.native.NativeCFFI.lime_hb_font_get_scale(font);
		final value = readVector(raw);
		#else
		final value = ppem ? font.ppem : font.scale;
		#end
		require(value.x == x && value.y == y, label);
	}

	#if (cpp && harness_capture)
	private static function readVector(raw:Dynamic):Vector2
	{
		if (raw == null) throw "The guarded hxcpp metric returned no CFFI record.";
		return new Vector2(Reflect.field(raw, "x"), Reflect.field(raw, "y"));
	}
	#end

	private static function assertOffice(font:HBFont, advances:Array<Int>):Void
	{
		final buffer = new HBBuffer();
		buffer.addUTF8("office", 0, -1);
		buffer.guessSegmentProperties();
		HB.shape(font, buffer);
		final glyphs = buffer.getGlyphInfo();
		require(buffer.contentType == HBBufferContentType.GLYPHS && glyphs.length == 4, "ligature count and buffer content type");
		require([for (glyph in glyphs) glyph.codepoint].join(",") == "82,2170,70,72", "ligature glyph IDs");
		require([for (glyph in glyphs) glyph.cluster].join(",") == "0,1,4,5", "ligature clusters");
		require([for (position in buffer.getGlyphPositions()) position.xAdvance].join(",") == advances.join(","), "ligature advances");
	}
	#end

	private static function require(condition:Bool, label:String):Void
	{
		if (!condition) throw 'Lime HarfBuzz font probe failed at $label';
	}
}
