import haxe.io.Bytes;
import lime.text.harfbuzz.HBBuffer;
import lime.text.harfbuzz.HBBufferClusterLevel;
import lime.text.harfbuzz.HBBufferContentType;
import lime.text.harfbuzz.HBDirection;
import lime.text.harfbuzz.HBScript;
import lime.utils.DataPointer;

class LimeHarfBuzzBufferProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final buffer = new HBBuffer();
		#if (lime_cffi && lime_harfbuzz)
		if (!buffer.allocationSuccessful || !buffer.preallocate(32) || buffer.length != 0
			|| buffer.replacementCodepoint != 0xFFFD || buffer.getGlyphInfo() != null || buffer.getGlyphPositions() != null
			|| buffer.segmentProperties != null)
			throw "Incorrect initial HarfBuzz buffer.";
		buffer.add(65, 7);
		buffer.add(66, 7);
		buffer.add(67, 3);
		if (buffer.contentType != HBBufferContentType.INVALID) throw "Single adds changed the buffer content type.";
		check(buffer, "65:7,66:7,67:3");
		buffer.reverseClusters();
		check(buffer, "67:3,65:7,66:7");
		buffer.reverse();
		check(buffer, "66:7,65:7,67:3");

		buffer.reset();
		buffer.addString("Aé🙂B", 1, 2);
		check(buffer, "233:1,65533:2");
		buffer.reset();
		buffer.addString("Aé🙂B", 0, -1);
		check(buffer, "65:0,233:1,128578:2,66:4");
		buffer.reset();
		buffer.addUTF8("Aé🙂B", 1, -1);
		check(buffer, "233:1,128578:3,66:7");
		buffer.guessSegmentProperties();
		if (buffer.direction != HBDirection.LTR || buffer.script != HBScript.LATIN || buffer.language.toString() != "c")
			throw "Incorrect guessed Latin properties.";

		buffer.flags = 3;
		buffer.clusterLevel = HBBufferClusterLevel.CHARACTERS;
		buffer.replacementCodepoint = 65;
		buffer.direction = HBDirection.RTL;
		buffer.language = "ar";
		buffer.script = HBScript.ARABIC;
		buffer.clearContents();
		if (buffer.flags != 3 || buffer.clusterLevel != HBBufferClusterLevel.CHARACTERS || buffer.replacementCodepoint != 65
			|| buffer.direction != HBDirection.INVALID || buffer.language.toString() != null || buffer.script != HBScript.INVALID
			|| buffer.contentType != HBBufferContentType.INVALID || buffer.length != 0)
			throw "Clearing content reset the wrong state.";
		buffer.length = 3;
		check(buffer, "0:0,0:0,0:0");
		buffer.length = 1;
		check(buffer, "0:0");

		buffer.reset();
		buffer.addUTF8("עברית", 0, -1);
		buffer.guessSegmentProperties();
		if (buffer.direction != HBDirection.RTL || buffer.script != HBScript.HEBREW || buffer.flags != 0
			|| buffer.clusterLevel != HBBufferClusterLevel.DEFAULT || buffer.replacementCodepoint != 0xFFFD)
			throw "Incorrect reset or guessed Hebrew properties.";

		buffer.reset();
		buffer.contentType = HBBufferContentType.GLYPHS;
		buffer.direction = HBDirection.RTL;
		for (glyph in [1, 3, 7, 2, 5]) buffer.add(glyph, 0);
		buffer.getGlyphPositions();
		buffer.normalizeGlyphs();
		check(buffer, "7:0,3:0,2:0,1:0,5:0");

		#if !(harness_capture && hl)
		final units = Bytes.alloc(12);
		units.setInt32(0, 0xD800);
		units.setInt32(4, 0x110000);
		units.setInt32(8, -1);
		final pointer = DataPointer.fromBytes(units);
		buffer.reset();
		buffer.addCodepoints(pointer, 3, 0, -1);
		check(buffer, "55296:0,1114112:1,-1:2");
		buffer.reset();
		buffer.addUTF32(pointer, 3, 0, -1);
		check(buffer, "65533:0,65533:1,65533:2");
		units.setUInt16(0, 65);
		units.setUInt16(2, 0xD83D);
		units.setUInt16(4, 0xDE42);
		units.setUInt16(6, 66);
		buffer.reset();
		buffer.addUTF16(pointer, 4, 1, -1);
		check(buffer, "128578:1,66:3");
		#end
		Sys.println("PASS Lime HarfBuzz buffer input, clusters, properties and normalization");
		#else
		buffer.addUTF8("ignored", 0, -1);
		if (buffer.allocationSuccessful || buffer.preallocate(1) || buffer.length != 0 || buffer.replacementCodepoint != 0
			|| buffer.getGlyphInfo() != null || buffer.getGlyphPositions() != null || buffer.segmentProperties != null)
			throw "Incorrect disabled HarfBuzz buffer.";
		#if js
		js.Browser.document.body.dataset.flightApp = "pass";
		#else
		Sys.println("PASS Lime HarfBuzz buffer disabled target");
		#end
		#end
	}

	#if (lime_cffi && lime_harfbuzz)
	private static function check(buffer:HBBuffer, expected:String):Void
	{
		final info = buffer.getGlyphInfo();
		final actual = [for (glyph in info) '${glyph.codepoint}:${glyph.cluster}'].join(",");
		if (actual != expected) throw 'Expected "$expected", got "$actual".';
		final positions = buffer.getGlyphPositions();
		if (positions.length != info.length) throw "Incorrect unshaped position count.";
		#if !harness_capture
		if (Lambda.exists(positions, position -> position.xAdvance != 0 || position.yAdvance != 0 || position.xOffset != 0 || position.yOffset != 0))
			throw "Flight returned nonzero positions for unshaped glyphs.";
		#end
	}
	#end
}
