import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display.CairoRenderer;
import openfl.display.Graphics;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.RenderEvent;
import openfl.geom.Matrix;
import openfl.text.StaticText;
#if js
import flight.esm.Signals;
import js.Browser;
import js.lib.Uint8Array;
#end

@:access(openfl.display.DisplayObject)
@:access(openfl.text.StaticText)
class StaticTextDisplayProbe
{
	private static inline final BACKGROUND = 0x182B39;
	private static inline final INK = 0x2A76B9;

	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final hardware = #if js true #else Sys.args().contains("--hardware") #end;
		final app = new Application();
		final window = app.createWindow({
			title: "OpenFL Cairo static text", width: 64, height: 48,
			context: {hardware: hardware, background: BACKGROUND}, parameters: {}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[Sys.args().length - 1], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		final stage = window.stage;
		stage.color = BACKGROUND;
		final label = new StaticText();
		if (label.text != null) throw "StaticText must start with the authored null default.";
		if (label.__graphics == null) throw "StaticText must own Graphics for its authored glyph outlines.";
		paintGlyphs(label.__graphics);
		final bounds = label.getBounds(label);
		if (bounds.x != 0 || bounds.y != 0 || bounds.width != 20 || bounds.height != 18)
			throw 'Unexpected authored glyph bounds $bounds.';
		final image = new BitmapData(32, 28, false, 0xFF000000 | BACKGROUND);
		image.draw(label, new Matrix(1, 0, 0, 1, 4, 5));
		if (image.getPixel(5, 9) != INK || image.getPixel(10, 9) != BACKGROUND || image.getPixel(22, 9) != INK
			|| image.getPixel(13, 20) != INK) throw "BitmapData.draw lost the authored glyph outlines.";
		image.dispose();

		#if openfl_flight_native_host
		label.__setText("LI");
		if (label.text != "LI") throw "The desktop label lost its authored string.";
		#end
		final parent = new Sprite();
		parent.x = 7;
		parent.y = 9;
		label.x = 13;
		label.y = 11;
		parent.addChild(label);
		stage.addChild(parent);

		#if js
		final gl:Dynamic = window.context.webgl;
		final pixel = new Uint8Array(4);
		Signals.connectSignal(cast window.onRender, _ -> {
			function checkPixel(x:Int, y:Int, expected:Int):Void
			{
				gl.readPixels(x, gl.drawingBufferHeight - y - 1, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixel);
				final actual = (pixel[0] << 16) | (pixel[1] << 8) | pixel[2];
				if (actual != expected) throw 'Unexpected StaticText Stage pixel at $x,$y.';
			}
			checkPixel(21, 24, INK);
			checkPixel(26, 24, BACKGROUND);
			checkPixel(38, 24, INK);
			checkPixel(29, 35, INK);
			Browser.document.body.dataset.renderEvent = "pass";
		});
		#else
		var callbacks = 0;
		if (!hardware)
		{
			if (window.context.type != "cairo") throw "A Cairo window is required.";
			label.addEventListener(RenderEvent.RENDER_CAIRO, event -> {
				if (!(event.renderer is CairoRenderer) || event.objectMatrix.tx != 20 || event.objectMatrix.ty != 20)
					throw "StaticText lost its Cairo renderer or world transform.";
				callbacks++;
			});
		}
		var frame = 0;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			if (++frame != 4) return;
			if (!hardware && callbacks == 0) throw "StaticText lost its software Stage callback.";
			Sys.println("OPENFL_STATIC_TEXT_READY");
		});
		app.exec();
		#end
	}

	private static function paintGlyphs(graphics:Graphics):Void
	{
		graphics.beginFill(INK);
		graphics.moveTo(0, 0);
		graphics.lineTo(4, 0);
		graphics.lineTo(4, 14);
		graphics.lineTo(12, 14);
		graphics.lineTo(12, 18);
		graphics.lineTo(0, 18);
		graphics.lineTo(0, 0);
		graphics.drawRect(16, 0, 4, 18);
		graphics.endFill();
	}
}
