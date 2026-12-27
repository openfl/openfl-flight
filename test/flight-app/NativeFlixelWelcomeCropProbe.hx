import haxe.crypto.Sha256;
import haxe.io.Bytes;
import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.geom.Matrix;
import openfl.text.Font;
import openfl.text.TextField;
import openfl.text.TextFormat;

class NativeFlixelWelcomeCropProbe
{
	private static inline var STOCK_CROP = "8ba66a5a9655d0fafab58f21fb1c72e971680ebd86cd9691a0e6c8a0f86d6f13";

	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final app = new Application();
		app.createWindow(cast {
			title: "Native Flixel welcome crop",
			width: 320,
			height: 48
			#if openfl_flight_native_host
			, flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		final font = Font.fromFile(Sys.args()[0]);
		if (font == null) throw "Supply the pinned HaxeFlixel nokiafc22.ttf font.";
		Font.registerFont(font);

		final field = new TextField();
		field.selectable = false;
		field.multiline = true;
		field.wordWrap = true;
		field.embedFonts = true;
		field.antiAliasType = ADVANCED;
		field.sharpness = 400;
		field.width = 312;
		final format = new TextFormat(font.fontName, 8, 0xFFFFFF);
		format.align = CENTER;
		field.defaultTextFormat = format;
		field.text = "WELCOME TO FLX INVADERS";
		field.height = Math.ceil(field.textHeight + 4);

		final bitmap = new BitmapData(312, Std.int(field.height), true, 0);
		bitmap.draw(field, new Matrix(1, 0, 0, 1, -1, -1));

		// The label is at (4, 4) on the 320×240 camera, enlarged 2×.
		// Sample the same 320×34 region at screen x=160 as the stock capture.
		final crop = Bytes.alloc(320 * 34);
		var white = 0;
		var partial = 0;
		for (y in 8...34)
		{
			for (x in 0...320)
			{
				final alpha = bitmap.getPixel32((x >> 1) + 76, (y >> 1) - 4) >>> 24;
				crop.set(y * 320 + x, alpha);
				if (alpha == 255) white++;
				else if (alpha != 0) partial++;
			}
		}
		bitmap.dispose();
		final digest = Sha256.make(crop).toHex();
		if (digest != STOCK_CROP) throw 'Flixel welcome crop differs: ${white} white, ${partial} partial, SHA-256 ${digest}.';
		Sys.println('PASS native Flixel welcome crop with ${white} white pixels (SHA-256 ${digest})');
	}
}
