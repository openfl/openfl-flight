import haxe.Json;
import lime.app.Application;
import lime.graphics.Image;
import lime.graphics.RenderContextType;
import lime.graphics.opengl.GL;
import lime.math.Rectangle;

class LimeWgpuReadbackProbe
{
	static function main():Void
	{
		#if stock_lime_readback
		harness.CaptureProvenance.requireReference();
		#end
		final limeApp = new Application();
		#if stock_lime_readback
		final native = limeApp.createWindow(cast {title: "Lime frame readback", width: 48, height: 32});
		#else
		final app = new openfl.display.Application();
		final backend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND");
		final desktop = app.createWindow(cast {title: "Lime frame readback", width: 48, height: 32, flightBackend: backend});
		final native:lime.ui.Window = desktop;
		if ((native.context.type == RenderContextType.CUSTOM) != (backend == "winit"))
			throw "The Lime window borrowed another renderer.";
		desktop.stage.color = 0x344556;
		final shape = new openfl.display.Shape();
		function paint(color:Int):Void
		{
			shape.graphics.clear();
			shape.graphics.beginFill(color);
			shape.graphics.drawRect(4, 3, 21, 10);
			shape.graphics.endFill();
		}
		paint(0xC42848);
		desktop.stage.addChild(shape);
		#end
		var frames = 0;
		var resized = false;
		native.onRender.add(context -> {
			if (resized && (native.width != 56 || native.height != 36)) return;
			#if stock_lime_readback
			if (context.type != RenderContextType.OPENGL) throw "The reference did not create an OpenGL context.";
			GL.clearColor(52 / 255., 69 / 255., 86 / 255., 1.0);
			GL.clear(GL.COLOR_BUFFER_BIT);
			GL.enable(GL.SCISSOR_TEST);
			GL.scissor(4, native.height - 13, 21, 10);
			if (resized) GL.clearColor(134 / 255., 180 / 255., 66 / 255., 1.0);
			else GL.clearColor(196 / 255., 40 / 255., 72 / 255., 1.0);
			GL.clear(GL.COLOR_BUFFER_BIT);
			GL.disable(GL.SCISSOR_TEST);
			#end
			if (++frames < 2) return;
			final entire = native.readPixels();
			final crop = native.readPixels(new Rectangle(5, 4, 7, 5));
			if (entire == null || crop == null) throw "The rendered frame was unavailable.";
			final width = resized ? 56 : 48;
			final height = resized ? 36 : 32;
			if (entire.width != width || entire.height != height || crop.width != 7 || crop.height != 5)
				throw "The frame or crop returned unexpected dimensions.";
			final pixels = [pixel(entire, 5, 4), pixel(entire, 40, 28), pixel(crop, 0, 0), pixel(crop, 6, 4)];
			final color = resized ? "86B442FF" : "C42848FF";
			final expected = [color, "344556FF", color, color];
			if (pixels.join(",") != expected.join(",")) throw 'Unexpected pixels $pixels';
			final outside = native.readPixels(new Rectangle(-2, -1, 5, 3));
			if (outside == null || outside.width != 5 || outside.height != 3 || pixel(outside, 0, 0) != "00000000"
				|| pixel(outside, 3, 2) != "344556FF") throw "The out-of-bounds pixels lost the requested dimensions or padding.";
			Sys.println(Json.stringify({pixels: pixels, size: [entire.width, entire.height], crop: [crop.width, crop.height]}));
			if (resized)
			{
				native.close();
			}
			else
			{
				resized = true;
				#if !stock_lime_readback
				paint(0x86B442);
				#end
				native.resize(56, 36);
			}
		});
		#if stock_lime_readback
		limeApp.exec();
		#else
		app.exec();
		#end
	}

	static function pixel(image:Image, x:Int, y:Int):String
		return StringTools.hex(image.getPixel32(x, y), 8);
}
