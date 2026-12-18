import lime.graphics.Image;
import lime.graphics.cairo.Cairo;
import lime.graphics.cairo.CairoFontFace;
import lime.graphics.cairo.CairoFTFontFace;
import lime.graphics.cairo.CairoGlyph;
import lime.graphics.cairo.CairoImageSurface;
import lime.text.Font;

class LimeCairoFontSmoke
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final image = new Image(null, 0, 0, 72, 24, 0, DATA);
		image.format = BGRA32;
		image.premultiplied = true;
		final surface = CairoImageSurface.fromImage(image);
		final context = new Cairo(surface);
		final glyph = selectFont(context, "openfl/assets/fonts/NotoSans-Regular.ttf");
		context.setFontSize(16);
		context.setSourceRGB(1, 1, 1);
		context.save();
		selectFont(context, "openfl/assets/fonts/NotoSerif-Regular.ttf");
		#if hl
		hl.Gc.major();
		#elseif cpp
		cpp.vm.Gc.run(true);
		#end
		context.restore();
		if (context.fontFace.status() != SUCCESS) throw "Cairo lost the saved font face.";

		context.showGlyphs([]);
		context.showGlyphs([new CairoGlyph(glyph, 2, 19)]);
		context.moveTo(26, 19);
		context.showText("A");
		if (context.currentPoint.x <= 26) throw "Cairo text did not advance the current point.";
		context.newPath();
		context.moveTo(50, 19);
		context.textPath("é");
		if (context.currentPoint.x <= 50) throw "Cairo text path did not advance the current point.";
		context.fill();
		surface.flush();
		if (context.status() != SUCCESS) throw "Cairo could not render the selected font.";

		var glyphPixels = 0;
		var textPathPixels = 0;
		for (y in 0...24)
		{
			for (x in 0...24)
			{
				final glyphAlpha = image.getPixel32(x, y) & 0xFF;
				final textAlpha = image.getPixel32(x + 24, y) & 0xFF;
				if (glyphAlpha != textAlpha) throw "Cairo text and glyph drawing used different font pixels.";
				if (glyphAlpha > 0) glyphPixels++;
				if (image.getPixel32(x + 48, y) & 0xFF > 0) textPathPixels++;
			}
		}
		if (glyphPixels < 30 || textPathPixels < 30) throw "Cairo did not draw the glyph and accented text path.";
		Sys.println('PASS Lime Cairo font lifetime, glyphs, and UTF-8 text ($glyphPixels, $textPathPixels)');
	}

	private static function selectFont(context:Cairo, path:String):Int
	{
		final font = Font.fromFile(path);
		final face:CairoFontFace = CairoFTFontFace.create(font, CairoFTFontFace.FT_LOAD_FORCE_AUTOHINT);
		if (face == null || face.status() != SUCCESS) throw 'Cairo could not load $path.';
		context.fontFace = face;
		return font.getGlyph("A");
	}
}
