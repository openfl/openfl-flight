import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display.BlendMode;
import openfl.display.DisplayObject;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;

class NativeCairoClipBlendProbe
{
	private static inline final BACKGROUND = 0x8090A0;
	private static inline final SOURCE = 0x80C060;
	private static inline final MULTIPLIED = 0x406C3C;

	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		// The guarded reference uses equivalent leaf clips for the expected frame.
		final clipContainer = Sys.args().contains("--parent-clips");
		#else
		final clipContainer = true;
		#end
		final app = new Application();
		final window = app.createWindow(cast {
			title: "OpenFL Cairo clip blend", width: 58, height: 44,
			context: {hardware: false, background: BACKGROUND}, parameters: {}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[Sys.args().length - 1], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		if (window.context.type != "cairo") throw "A Cairo window is required.";
		final stage = window.stage;
		stage.color = BACKGROUND;

		final root = new Sprite();
		addRow(root, 8, false, clipContainer);
		addRow(root, 26, true, clipContainer);
		final bitmap = new BitmapData(58, 44, false, 0xFF000000 | BACKGROUND);
		bitmap.draw(root, new Matrix(1, 0, 0, 1, 2, 1));
		final pixels = [bitmap.getPixel(11, 11), bitmap.getPixel(23, 11), bitmap.getPixel(33, 11),
			bitmap.getPixel(11, 29), bitmap.getPixel(23, 29), bitmap.getPixel(33, 29)];
		bitmap.dispose();
		final expected = [MULTIPLIED, BACKGROUND, MULTIPLIED, MULTIPLIED, BACKGROUND, MULTIPLIED];
		if (pixels.join(",") != expected.join(",")) throw 'Unexpected pixels around the Cairo clip scopes $pixels.';

		stage.addChild(root);
		var frame = 0;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			if (++frame == 4) Sys.println("OPENFL_CAIRO_CLIP_BLEND_READY");
		});
		app.exec();
	}

	private static function addRow(root:Sprite, y:Int, mask:Bool, clipContainer:Bool):Void
	{
		// Start each row with the normal operator.
		root.addChild(rectangle(2, y, 2, 2, BACKGROUND));
		final group = new Sprite();
		group.x = 8;
		group.y = y;
		root.addChild(group);
		final clipped = rectangle(0, 0, 16, 10, SOURCE);
		clipped.blendMode = BlendMode.MULTIPLY;
		group.addChild(clipped);
		final clipTarget:DisplayObject = clipContainer ? group : clipped;
		if (mask)
		{
			final outline = rectangle(0, 0, 12, 10, 0);
			group.addChild(outline);
			clipTarget.mask = outline;
		}
		else clipTarget.scrollRect = new Rectangle(0, 0, 12, 10);
		final sibling = rectangle(30, y, 12, 10, SOURCE);
		sibling.blendMode = BlendMode.MULTIPLY;
		root.addChild(sibling);
	}

	private static function rectangle(x:Float, y:Float, width:Float, height:Float, color:Int):Shape
	{
		final shape = new Shape();
		shape.x = x;
		shape.y = y;
		shape.graphics.beginFill(color);
		shape.graphics.drawRect(0, 0, width, height);
		shape.graphics.endFill();
		return shape;
	}
}
