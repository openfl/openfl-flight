import openfl.Vector;
import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display.Shape;
import openfl.events.Event;
import openfl.geom.Rectangle;

#if js
import js.Browser;
#end

class StageScale9TriangleOverlapProbe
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
			title: "Stage scale9 triangle overlap",
			width: 86,
			height: #if js 104 #else 120 #end,
			#if js element: Browser.document.body, #end
			context: {background: 0x000000, hardware: #if js !canvas #else Sys.getEnv("OPENFL_FLIGHT_TEST_BATCH_RENDERING") == "1" #end
				#if js , type: cast(canvas ? "canvas" : "webgl") #end}
			#if (!harness_capture && !js) , flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND"), storageRoot: Sys.args()[0] #end
		});
		window.stage.color = 0;
		window.stage.addChild(makeShape(10, false));
		window.stage.addChild(makeShape(36, true));
		window.stage.addChild(makeOutsideUVShape(56, true));
		window.stage.addChild(makeOutsideUVShape(78, false));
		window.stage.addChild(makeOrderedTriangles());
		#if !js
		final texture = new BitmapData(4, 4, false);
		for (row in 0...4)
		{
			for (column in 0...4)
				texture.setPixel(column, row, ((32 + column * 64) << 16) | ((32 + row * 64) << 8) | 128);
		}
		// The 16-pixel scale9 square maps each pixel center to an integer U and V.
		window.stage.addChild(makeTexturedSquare(12, texture, true, -0.0625, 1.9375, -0.0625, 1.9375));
		window.stage.addChild(makeTexturedSquare(44, new BitmapData(2, 2, true, 0x8000C0F0), false, 0, 1));
		final wide = new BitmapData(2048, 1, false, 0xB00040);
		for (column in 0...1024)
			wide.setPixel(2 * column + 1, 0, 0x40C080);
		window.stage.addChild(makeTexturedSquare(66, wide, false, 1023.5 / 2048, 1039.5 / 2048));
		#end

		var frame = 0;
		window.stage.addEventListener(Event.ENTER_FRAME, _ -> {
			if (++frame != 3) return;
			#if js
			Browser.document.body.dataset.triangleOverlap = "ready";
			#else
			Scale9PaintCheck.requireComplete(window.stage);
			Sys.println("OPENFL_TRIANGLE_OVERLAP_READY");
			#end
		});
		#if (!js || harness_capture)
		app.exec();
		#end
	}

	private static function makeShape(y:Float, textured:Bool):Shape
	{
		final shape = new Shape();
		shape.x = 12;
		shape.y = y;
		shape.scaleX = 3;
		shape.scale9Grid = new Rectangle(4, 4, 8, 8);
		final vertices = Vector.ofArray([0.0, 0, 16, 0, 0, 16, 3, 1, 3, 15, 17, 1]);
		if (textured)
		{
			final texture = new BitmapData(2, 2, true, 0x80F04020);
			texture.setPixel32(1, 0, 0x8020E080);
			texture.setPixel32(1, 1, 0x8020E080);
			shape.graphics.beginBitmapFill(texture, null, false, false);
			shape.graphics.drawTriangles(vertices, null,
				Vector.ofArray([0.0, 0, 2, 0.4, 0, 3, 0, 1, 4, 0.6, 0, 5, 0.6, 1, 6, 1, 0, 7]));
		}
		else
		{
			shape.graphics.beginFill(0xF04020, 0.5);
			shape.graphics.drawTriangles(vertices);
		}
		shape.graphics.endFill();
		return shape;
	}

	private static function makeOutsideUVShape(y:Float, repeat:Bool):Shape
	{
		final shape = new Shape();
		shape.x = 12;
		shape.y = y;
		shape.scaleX = 3;
		shape.scale9Grid = new Rectangle(4, 4, 8, 4);
		final texture = new BitmapData(3, 2, false, 0xFFFF0000);
		texture.fillRect(new Rectangle(1, 0, 1, 2), 0xFF00FF00);
		texture.fillRect(new Rectangle(2, 0, 1, 2), 0xFF0000FF);
		shape.graphics.beginBitmapFill(texture, null, repeat, false);
		shape.graphics.drawTriangles(Vector.ofArray([0.0, 0, 20, 0, 20, 12, 0, 12]), Vector.ofArray([0, 1, 2, 0, 2, 3]),
			Vector.ofArray([-0.35, -0.25, 2, 1.65, -0.25, 3, 1.65, 0.75, 4, -0.35, 0.75, 5]));
		shape.graphics.endFill();
		return shape;
	}

	private static function makeOrderedTriangles():Shape
	{
		final shape = new Shape();
		shape.x = 66;
		shape.y = 10;
		final graphics = shape.graphics;
		graphics.beginFill(0x00FF00);
		graphics.drawRect(0, 0, 18, 14);
		graphics.beginFill(0xFF0000, 64 / 255);
		graphics.drawTriangles(Vector.ofArray([1.0, 1, 14, 1, 1, 12, 16, 12]),
			Vector.ofArray([0, 1, 2, 99, 1, 3, 1, 2, 3, 0, 1, 2]), null, POSITIVE);
		graphics.beginFill(0x0000FF);
		graphics.drawRect(2, 8, 4, 4);
		graphics.endFill();
		return shape;
	}

	#if !js
	private static function makeTexturedSquare(x:Float, texture:BitmapData, repeat:Bool, left:Float, right:Float, top:Float = 0,
			bottom:Float = 1):Shape
	{
		final shape = new Shape();
		shape.x = x;
		shape.y = 96;
		shape.scaleX = shape.scaleY = 2;
		shape.scale9Grid = new Rectangle(2, 2, 4, 4);
		shape.graphics.beginBitmapFill(texture, null, repeat, false);
		shape.graphics.drawTriangles(Vector.ofArray([0.0, 0, 8, 0, 8, 8, 0, 8]), Vector.ofArray([0, 1, 2, 0, 2, 3]),
			Vector.ofArray([left, top, right, top, right, bottom, left, bottom]));
		shape.graphics.endFill();
		return shape;
	}
	#end
}
