import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display.CapsStyle;
import openfl.display.JointStyle;
import openfl.display.LineScaleMode;
import openfl.display.Shape;
import openfl.events.Event;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;

#if js
import js.Browser;
#end

class StageScale9BitmapStrokeProbe
{
	static function main():Void
	{
		#if harness_capture
		final source = harness.CaptureProvenance.requireReference();
		#if js trace(source); #else Sys.println(source); #end
		#end
		#if js
		final canvas = Browser.location.search.indexOf("canvas") >= 0;
		#end
		final app = new Application();
		final window = app.createWindow(cast {
			title: "Stage scale9 bitmap strokes",
			width: 136,
			height: 140,
			#if js element: Browser.document.body, #end
			context: {background: 0x000000, hardware: #if js !canvas #else false #end #if js , type: cast(canvas ? "canvas" : "webgl") #end}
			#if (!harness_capture && !js) , flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND"), storageRoot: Sys.args()[0] #end
		});
		#if js
		if ((window.context.type : String) != (canvas ? "canvas" : "webgl")) throw "Unexpected browser render context.";
		#end
		final stage = window.stage;
		stage.color = 0;
		stage.addChild(drawStroke(8, true, new Matrix(1, 0, 0, 1, 3, 2), true));
		stage.addChild(drawStroke(40, false, new Matrix(1, 0, 0, 1, 12, 2), true));
		stage.addChild(drawStroke(72, true, null, true, true));
		stage.addChild(drawStroke(104, false, new Matrix(1, 0, 0, 1, 12, 2), false));
		for (stroke in [drawStroke(8, true, new Matrix(1, 0, 0, 1, 3, 2), false, true),
			drawStroke(40, false, new Matrix(1, 0, 0, 1, 6, 3), false, true), drawStroke(72, true, null, false, true)])
		{
			stroke.x = 90;
			stage.addChild(stroke);
		}
		final source = drawStroke(104, true, null, false, true);
		final copy = new Shape();
		copy.x = 90;
		copy.y = source.y;
		copy.graphics.copyFrom(source.graphics);
		source.graphics.clear();
		stage.addChild(copy);

		var frames = 0;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			if (++frames == 2)
			{
				copy.graphics.beginFill(0x182030);
				copy.graphics.drawRect(-2, 0, 4, 3);
				copy.graphics.endFill();
			}
			if (frames != 3) return;
			#if js
			Browser.document.body.dataset.bitmapStroke = "ready";
			#else
			Scale9PaintCheck.requireComplete(stage);
			Sys.println("OPENFL_BITMAP_STROKE_READY");
			#end
		});
		#if (!js || harness_capture)
		app.exec();
		#end
	}

	private static function drawStroke(y:Float, repeat:Bool, matrix:Matrix, grid:Bool, split:Bool = false):Shape
	{
		final shape = new Shape();
		shape.x = 12;
		shape.y = y;
		if (grid)
		{
			shape.scaleX = 2;
			shape.scaleY = 1.5;
			shape.scale9Grid = new Rectangle(8, 6, 16, 8);
		}

		final pixels = new BitmapData(repeat ? 8 : 12, 8, true);
		final palette = [0xFFEC301C, 0xFF40CC68, 0xFF2340EC, 0xFFF0C038];
		for (py in 0...pixels.height)
			for (px in 0...pixels.width)
				pixels.setPixel32(px, py, palette[(Std.int(px / 2) + 2 * Std.int(py / 2)) % palette.length]);

		final graphics = shape.graphics;
		graphics.beginFill(0x182030);
		graphics.drawRect(split ? 3 : 0, split ? 2 : 0, 32, 20);
		graphics.endFill();
		graphics.lineStyle(4, 0, 1, false, LineScaleMode.NORMAL, CapsStyle.NONE, JointStyle.BEVEL);
		graphics.lineBitmapStyle(pixels, matrix, repeat, false);
		if (split)
		{
			graphics.drawRect(7, 6, 8, 12);
			graphics.drawRect(23, 6, 8, 12);
		}
		else
		{
			graphics.drawRect(4, 4, 24, 12);
		}
		if (!grid)
		{
			graphics.lineBitmapStyle(pixels, new Matrix(1, 0, 0, 1, 6, 22), repeat, false);
			graphics.drawRect(4, 23, 24, 8);
		}
		return shape;
	}
}
