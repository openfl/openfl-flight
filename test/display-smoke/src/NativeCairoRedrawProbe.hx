import openfl.display.Application;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.Shape;
import openfl.events.Event;
import openfl.events.RenderEvent;
import openfl.geom.Rectangle;

class NativeCairoRedrawProbe
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final app = new Application();
		final window = app.createWindow(cast {
			title: "OpenFL Cairo redraw",
			width: 72,
			height: 56,
			context: {hardware: false},
			parameters: {}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[0], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		if (window.context.type != "cairo") throw "A Cairo window is required.";
		final stage = window.stage;
		stage.color = 0x182838;
		final pixels = new BitmapData(14, 12, false, 0xFF2476A8);
		final bitmap = new Bitmap(pixels);
		bitmap.x = 7;
		bitmap.y = 9;
		stage.addChild(bitmap);
		final shape = new Shape();
		shape.x = 35;
		shape.y = 24;
		shape.graphics.beginFill(0xD08048);
		shape.graphics.drawRect(0, 0, 14, 12);
		shape.graphics.endFill();
		stage.addChild(shape);
		var draws = 0;
		var renders = 0;
		var frame = 0;
		final expected = [0, 1, 1, 2, 3, 4, 5, 6, 7, 7, 7];
		bitmap.addEventListener(RenderEvent.RENDER_CAIRO, _ -> draws++);
		stage.addEventListener(Event.RENDER, _ -> renders++);
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			if (++frame <= expected.length)
			{
				if (draws != expected[frame - 1] || renders != (frame < 4 ? 0 : 1))
					throw 'Unexpected Cairo redraw count in frame $frame. Draws $draws, render events $renders.';
				Sys.println('frame $frame $draws $renders');
			}
			switch (frame)
			{
				case 3:
					stage.invalidate();
				case 4:
					stage.color = 0x403020;
				case 5:
					pixels.fillRect(new Rectangle(0, 0, 7, 12), 0xFF30A050);
				case 6:
					shape.visible = false;
				case 7:
					shape.visible = true;
				case 8:
					shape.rotation = 90;
				case 11:
					Sys.println("OPENFL_CAIRO_REDRAW_READY");
				default:
			}
		});
		app.exec();
	}
}
