import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display.CairoRenderer;
import openfl.display.DisplayObjectContainer;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.RenderEvent;
import openfl.geom.Matrix;
import openfl.text.Font;
import openfl.text.TextField;
import openfl.text.TextFieldType;
import openfl.text.TextFormat;

class NativeCairoTextFieldProbe
{
	private static inline var WIDTH = 112;
	private static inline var HEIGHT = 66;
	private static inline var BACKGROUND = 0x243752;

	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final font = Font.fromFile(Sys.args()[0]);
		if (font == null) throw "Could not load the Cairo text probe font.";
		Font.registerFont(font);
		final calls:Array<String> = [];
		if (Sys.args().contains("--bitmap"))
		{
			final root = new Sprite();
			final field = populate(root, font.fontName, calls);
			for (frame in 1...4)
			{
				update(frame, field);
				final image = new BitmapData(WIDTH, HEIGHT, true, 0xFF000000 | BACKGROUND);
				image.draw(root, new Matrix(1, 0, 0, 1, 2, 3));
				checkCalls(calls);
				checkPixels(image, frame);
				image.dispose();
			}
			final plainRoot = new Sprite();
			update(1, populate(plainRoot, font.fontName, null));
			final image = new BitmapData(WIDTH, HEIGHT, true, 0xFF000000 | BACKGROUND);
			image.draw(plainRoot, new Matrix(1, 0, 0, 1, 2, 3));
			checkPixels(image, 1, false);
			image.dispose();
			Sys.println("PASS Cairo TextField BitmapData callbacks and pixels");
			return;
		}
		final app = new Application();
		final window = app.createWindow(cast {
			title: "OpenFL Cairo text",
			width: WIDTH,
			height: HEIGHT,
			context: {hardware: false},
			parameters: {}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[1], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		if (window.context.type != "cairo") throw "A Cairo window is required.";
		window.stage.color = BACKGROUND;
		final field = populate(window.stage, font.fontName, calls);
		var frame = 0;
		var draws = 0;
		window.stage.addEventListener(Event.ENTER_FRAME, _ -> {
			frame++;
			if (calls.length > 0)
			{
				checkCalls(calls);
				draws++;
			}
			update(frame, field);
			if (frame == 4)
			{
				window.stage.focus = field;
				field.setSelection(2, 5);
			}
			if (frame == 6)
			{
				if (draws < 4) throw 'Unexpected Cairo TextField window redraw count $draws.';
				Sys.println("OPENFL_CAIRO_TEXT_READY");
			}
		});
		app.exec();
	}

	private static function populate(root:DisplayObjectContainer, family:String, calls:Array<String>):TextField
	{
		final field = new TextField();
		field.x = 10;
		field.y = 9;
		field.width = 88;
		field.height = 37;
		field.type = TextFieldType.INPUT;
		field.background = true;
		field.backgroundColor = 0xF4E9D8;
		field.border = true;
		field.borderColor = 0x466078;
		field.embedFonts = true;
		field.defaultTextFormat = new TextFormat(family, 19, 0x253897);
		root.addChild(field);
		final mask = new Shape();
		mask.graphics.beginFill(0);
		mask.graphics.drawRect(15, 7, 87, 43);
		mask.graphics.endFill();
		root.addChild(mask);
		field.mask = mask;
		if (calls != null) field.addEventListener(RenderEvent.RENDER_CAIRO, event -> {
			if (event.objectMatrix.tx != field.x || event.objectMatrix.ty != field.y) throw "Unexpected Cairo text transform.";
			calls.push("text");
			final renderer:CairoRenderer = cast event.renderer;
			renderer.applyMatrix(event.objectMatrix);
			renderer.cairo.setSourceRGB(0.8, 0.2, 0.4);
			renderer.cairo.rectangle(2, 32, 8, 3);
			renderer.cairo.fill();
		});
		final shape = new Shape();
		shape.graphics.beginFill(0x518A38);
		shape.graphics.drawRect(9, 52, 14, 7);
		shape.graphics.endFill();
		if (calls != null) shape.addEventListener(RenderEvent.RENDER_CAIRO, _ -> calls.push("shape"));
		root.addChild(shape);
		return field;
	}

	private static function update(frame:Int, field:TextField):Void
	{
		if (frame == 1 || frame == 3)
		{
			field.text = frame == 1 ? "Open Cairo" : "Flight text";
			final format = new TextFormat();
			format.color = 0xA73B2A;
			format.underline = true;
			field.setTextFormat(format, 5, field.length);
		}
		if (frame == 2) field.backgroundColor = 0xE2F0D9;
	}

	private static function checkCalls(calls:Array<String>):Void
	{
		if (calls.join("|") != "text|shape") throw 'Unexpected Cairo callback order $calls.';
		calls.resize(0);
	}

	private static function checkPixels(image:BitmapData, frame:Int, marker:Bool = true):Void
	{
		final probes = [
			{x: 14, y: 38, color: 0xFF000000 | BACKGROUND},
			{x: 77, y: 35, color: frame == 1 ? 0xFFF4E9D8 : 0xFFE2F0D9},
			{x: 66, y: 12, color: 0xFF466078},
			{x: 20, y: 44, color: marker ? 0xFFCC3366 : 0xFFF4E9D8},
			{x: 15, y: 57, color: 0xFF518A38}
		];
		for (probe in probes)
		{
			final actual = image.getPixel32(probe.x, probe.y);
			if (actual != probe.color) throw 'Unexpected Cairo TextField pixel ${probe.x},${probe.y}: ${StringTools.hex(actual, 8)}.';
		}
		var blue = 0;
		var red = 0;
		for (y in 13...35)
			for (x in 17...100)
			{
				final color = image.getPixel32(x, y);
				final r = (color >>> 16) & 255;
				final g = (color >>> 8) & 255;
				final b = color & 255;
				if (b > r + 30 && b > g + 30) blue++;
				if (r > g + 50 && r > b + 50) red++;
			}
		Sys.println('Cairo text colored pixels in frame $frame $blue $red');
		if (blue < 50 || red < 45) throw "Cairo TextField glyphs or the second format run did not render.";
	}
}
