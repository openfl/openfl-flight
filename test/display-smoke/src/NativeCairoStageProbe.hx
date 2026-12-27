import haxe.Timer;
import openfl.display.Application;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.CairoRenderer;
import openfl.display.NativeWindow;
import openfl.display.NativeWindowInitOptions;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.display.Stage;
import openfl.events.RenderEvent;
import openfl.geom.Rectangle;

class NativeCairoStageProbe
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final app = new Application();
		final main = app.createWindow(cast {
			title: "OpenFL Cairo primary",
			width: 80,
			height: 60,
			resizable: true,
			context: {hardware: false},
			parameters: {}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[0], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		final other = new NativeWindow(new NativeWindowInitOptions());
		main.move(16, 16);
		other.title = "OpenFL Cairo secondary";
		other.x = 160;
		other.y = 16;
		other.width = 84;
		other.height = 64;
		other.visible = true;

		var ready = 0;
		final report = () -> {
			if (++ready == 2) Sys.println("OPENFL_CAIRO_STAGE_READY");
		};
		prepare(main.stage, 0x14283C, 100, 72, report);
		prepare(other.stage, 0x3C2814, 108, 76, report);
		app.exec();
	}

	static function prepare(stage:Stage, color:UInt, width:Int, height:Int, ready:Void->Void):Void
	{
		final window = stage.window;
		if (window.context.type != "cairo" || window.context.cairo == null) throw "Window has no Cairo context.";
		stage.color = color;
		final parent = new Sprite();
		parent.x = 14;
		parent.y = 9;
		parent.scrollRect = new Rectangle(1, 2, 32, 22);
		parent.graphics.beginFill(0x204080);
		parent.graphics.drawRect(0, 0, 40, 32);
		parent.graphics.endFill();
		stage.addChild(parent);
		final bitmap = new Bitmap(new BitmapData(9, 7, false, 0xD0A020));
		bitmap.x = 29;
		bitmap.y = 12;
		parent.addChild(bitmap);
		final foreground = new Shape();
		foreground.graphics.beginFill(0x207040);
		foreground.graphics.drawRect(20, 15, 5, 8);
		foreground.graphics.endFill();
		stage.addChild(foreground);
		final scaled = new Shape();
		scaled.x = 55;
		scaled.y = 14;
		scaled.graphics.beginFill(0x70A040);
		scaled.graphics.drawRect(0, 0, 10, 10);
		scaled.graphics.beginFill(0x7050A0);
		scaled.graphics.drawRect(3, 3, 4, 4);
		scaled.graphics.endFill();
		scaled.scale9Grid = new Rectangle(3, 3, 4, 4);
		scaled.scaleX = 2;
		stage.addChild(scaled);

		var requestedResize = false;
		var requestedChange = false;
		var changed = false;
		var reported = false;
		var activeRenderer:CairoRenderer = null;
		parent.addEventListener(RenderEvent.RENDER_CAIRO, event -> {
			final renderer = cast(event.renderer, CairoRenderer);
			if (activeRenderer == null) activeRenderer = renderer;
			if (renderer != activeRenderer) throw "The Cairo renderer changed between frames.";
			final matrix = event.objectMatrix;
			if (matrix.a != 1 || matrix.d != 1 || matrix.tx != 13 || matrix.ty != 7 || renderer.cairo != window.context.cairo)
				throw "Unexpected Cairo Stage callback matrix or context.";
			renderer.applyMatrix(matrix);
			final cairo = renderer.cairo;
			cairo.setSourceRGB(0.8, 0.2, 0.4);
			cairo.rectangle(4, 5, 17, 12);
			cairo.fill();
			if (!requestedResize)
			{
				requestedResize = true;
				Timer.delay(() -> window.resize(width, height), 1);
			}
			if (!requestedChange && stage.stageWidth == width && stage.stageHeight == height)
			{
				requestedChange = true;
				Timer.delay(() -> {
					stage.color = color + 0x050709;
					foreground.x = 3;
					scaled.scaleX = 3;
					changed = true;
					stage.invalidate();
				}, 1);
			}
			if (changed && !reported)
			{
				reported = true;
				ready();
			}
		});
	}
}
