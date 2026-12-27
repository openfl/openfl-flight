import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.geom.Matrix;
import openfl.text.Font;
import openfl.text.TextField;
import openfl.text.TextFormat;

class NativeEmbeddedTextBitmapProbe
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final args = Sys.args();
		final registered = !args.contains("--unregistered");
		final app = new Application();
		app.createWindow(cast {
			title: "Embedded text bitmap probe",
			width: 120,
			height: 48,
			context: {hardware: false}
			#if !harness_capture
			, storageRoot: args[1], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		final font = Font.fromFile(args[0]);
		if (font == null) throw "Unable to load the probe font.";
		if (registered) Font.registerFont(font);

		final text = new TextField();
		text.defaultTextFormat = new TextFormat(font.fontName, 16, 0xFFFFFF);
		text.width = 120;
		text.height = 28;
		text.embedFonts = true;
		text.text = "Native text";

		final pixels = new BitmapData(120, 28, true, 0);
		pixels.draw(text, new Matrix(1, 0, 0, 1, -1, -1));
		var painted = 0;
		for (y in 0...pixels.height)
		{
			for (x in 0...pixels.width)
			{
				if ((pixels.getPixel32(x, y) >>> 24) != 0) painted++;
			}
		}
		Sys.println('Embedded font ${font.fontName}, registered ${registered}, painted pixels ${painted}');
		if (registered ? painted < 8 : painted != 0) throw "Unexpected embedded text bitmap pixels.";
		Sys.println("PASS embedded TextField to BitmapData");
	}
}
