import openfl.display.BitmapData;
import openfl.geom.Matrix;
import openfl.text.Font;
import openfl.text.TextField;
import openfl.text.TextFieldAutoSize;
import openfl.text.TextFormat;
import openfl.utils.Assets;

using Lambda;

class NativeFlixelTextSmoke
{
	private static inline var FACE = "Noto Serif Regular";

	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final registered = Font.enumerateFonts(false).copy();
		final font = Assets.getFont("fonts/label.ttf");
		final field = new TextField();
		field.width = 148;
		field.embedFonts = true;
		field.autoSize = TextFieldAutoSize.LEFT;
		field.defaultTextFormat = new TextFormat(FACE, 18, 0xFFFFFF);
		field.text = "WELCOME";

		final bitmap = new BitmapData(152, 32, true, 0);
		bitmap.draw(field, new Matrix(1, 0, 0, 1, -1, -1));
		var ink = 0;
		for (y in 0...bitmap.height)
			for (x in 0...bitmap.width)
				if (bitmap.getPixel32(x, y) >>> 24 != 0) ink++;
		bitmap.dispose();

		final hasFace = registered.exists(face -> face.fontName == FACE);
		Sys.println('Project font: ${font.fontName}, registered at startup: ${hasFace}, label pixels: ${ink}');
		if (font.fontName != FACE || !hasFace || ink < 20) Sys.exit(1);
		Sys.println("PASS native Flixel project font and BitmapData label");
		Sys.exit(0);
	}
}
