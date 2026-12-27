import openfl.display.Application;
import openfl.display.CapsStyle;
import openfl.display.GradientType;
import openfl.display.InterpolationMethod;
import openfl.display.JointStyle;
import openfl.display.LineScaleMode;
import openfl.display.Shape;
import openfl.display.SpreadMethod;
import openfl.events.Event;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;

#if js
import js.Browser;
#end

class StageScale9GradientStrokeProbe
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
			title: "Stage scale9 gradient strokes",
			width: 96,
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
		stage.addChild(drawStroke(8, GradientType.LINEAR, SpreadMethod.PAD));
		stage.addChild(drawStroke(40, GradientType.RADIAL, SpreadMethod.PAD));
		stage.addChild(drawStroke(72, GradientType.LINEAR, SpreadMethod.REPEAT));
		stage.addChild(drawStroke(104, GradientType.LINEAR, SpreadMethod.REFLECT));

		var frames = 0;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			if (++frames != 3) return;
			#if js
			Browser.document.body.dataset.gradientStroke = "ready";
			#else
			Scale9PaintCheck.requireComplete(stage);
			Sys.println("OPENFL_GRADIENT_STROKE_READY");
			#end
		});
		#if (!js || harness_capture)
		app.exec();
		#end
	}

	private static function drawStroke(y:Float, type:GradientType, spread:SpreadMethod):Shape
	{
		final shape = new Shape();
		shape.x = 12;
		shape.y = y;
		shape.scaleX = 2;
		shape.scaleY = 1.5;
		shape.scale9Grid = new Rectangle(8, 6, 16, 8);
		final graphics = shape.graphics;
		graphics.beginFill(0x182030);
		graphics.drawRect(0, 0, 32, 20);
		graphics.endFill();
		graphics.lineStyle(4, 0, 1, false, LineScaleMode.NORMAL, CapsStyle.NONE, JointStyle.BEVEL);
		final paint = new Matrix();
		if (type == GradientType.RADIAL)
			paint.createGradientBox(26, 26, Math.PI / 6, 2, -3);
		else if (spread == SpreadMethod.PAD)
			paint.createGradientBox(26, 20, 0, 3, 0);
		else
			paint.createGradientBox(11, 20, spread == SpreadMethod.REFLECT ? Math.PI / 10 : 0, 2, 0);
		graphics.lineGradientStyle(type, [0xEC301C, 0x40CC68, 0x2340EC], [1, 1, 1], [0, 128, 255], paint, spread,
			InterpolationMethod.RGB, type == GradientType.RADIAL ? 0.45 : 0);
		graphics.drawRect(4, 4, 24, 12);
		return shape;
	}
}
