import lime.text.UTF8String;
import lime.text.harfbuzz.HBBufferClusterLevel;
import lime.text.harfbuzz.HBBufferContentType;
import lime.text.harfbuzz.HBBufferFlags;
import lime.text.harfbuzz.HBBufferSerializeFlags;
import lime.text.harfbuzz.HBBufferSerializeFormat;
import lime.text.harfbuzz.HBDirection;
import lime.text.harfbuzz.HBFeature;
import lime.text.harfbuzz.HBGlyphExtents;
import lime.text.harfbuzz.HBGlyphInfo;
import lime.text.harfbuzz.HBGlyphPosition;
import lime.text.harfbuzz.HBMemoryMode;
import lime.text.harfbuzz.HBScript;
import lime.text.harfbuzz.HBSegmentProperties;

class LimeHarfBuzzValuesProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final text:UTF8String = "A🙂Ω";
		if (text.length != 3 || text.charAt(1) != "🙂") throw "Lime text indices must count Unicode code points.";
		if (HBScript.LATIN != tag("Latn") || HBScript.ARABIC != tag("Arab") || HBScript.DEVANAGARI != tag("Deva")
			|| HBScript.UNKNOWN != tag("Zzzz") || HBScript.COMMON != tag("Zyyy"))
			throw "HarfBuzz scripts must retain their four-byte tags.";
		if (HBDirection.LTR != 4 || HBDirection.RTL != 5 || HBDirection.TTB != 6 || HBDirection.BTT != 7)
			throw "HarfBuzz direction constants differ.";
		final flags:HBBufferFlags = HBBufferFlags.BOT | HBBufferFlags.EOT;
		final serialization:HBBufferSerializeFormat = tag("TEXT");
		if (flags != 3 || HBBufferSerializeFlags.NO_POSITIONS != 2 || HBBufferClusterLevel.CHARACTERS != 2
			|| HBBufferContentType.GLYPHS != 2 || HBMemoryMode.READONLY_MAY_MAKE_WRITABLE != 3 || serialization != 0x54455854)
			throw "HarfBuzz buffer options differ.";

		final info = new HBGlyphInfo();
		info.codepoint = 36;
		info.mask = 1;
		info.cluster = 4;
		final position = new HBGlyphPosition();
		position.xAdvance = 58;
		position.xOffset = -3;
		position.yAdvance = 2;
		position.yOffset = -7;
		if (info.codepoint != 36 || info.mask != 1 || info.cluster != 4 || position.xAdvance != 58 || position.xOffset != -3
			|| position.yAdvance != 2 || position.yOffset != -7)
			throw "HarfBuzz glyph records must preserve their numeric values.";
		if (new HBFeature() == null || new HBGlyphExtents() == null || new HBSegmentProperties() == null)
			throw "A HarfBuzz record could not be constructed.";

		#if js
		js.Browser.document.body.dataset.flightApp = "pass";
		#else
		Sys.println("PASS Lime HarfBuzz script tags, directions, options and glyph records");
		#end
	}

	static function tag(text:String):Int
	{
		return text.charCodeAt(0) << 24 | text.charCodeAt(1) << 16 | text.charCodeAt(2) << 8 | text.charCodeAt(3);
	}
}
