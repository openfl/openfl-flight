import haxe.crypto.Sha256;
import haxe.io.BytesBuffer;
import openfl.display.Application;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.DisplayObjectContainer;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.RenderEvent;
import openfl.filters.ColorMatrixFilter;
import openfl.geom.ColorTransform;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;
import openfl.text.TextField;

private typedef TintObjects =
{
	final group:Sprite;
	final filtered:Bitmap;
}

class NativeCairoColorTransformProbe
{
	private static inline var WIDTH = 114;
	private static inline var HEIGHT = 68;
	private static inline var BACKGROUND = 0x26405A;

	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		if (Sys.args().contains("--bitmap"))
		{
			final root = new Sprite();
			root.transform.colorTransform = new ColorTransform(0.5, 1, 1, 1, 7, 0, 0);
			final objects = populate(root);
			#if harness_capture
			final initial = "e7fda1eedfcb3b4c216e9e411a8862b1a6f2552429866872a5b241b5e761e7c5";
			final expected = [
				initial, initial,
				"e255fa0044a0f817b4867b8fe1f15ab85a955e4be51cb9b8be844ddd968f6cb0",
				"e46d677ee0258d4e8a9eb58c142696d25c9af43a6f9d44620d091ea7538a1220",
				"8eb255fe4811cbb62d3b23b6e75b05d9f23fdd7527cd141bd8b26fc73c16da3d"
			];
			#else
			// The same reference Cairo scene with Flash-order color composition and inversion.
			final initial = "5060ca8683b1ea3a21f777b686869a7ae79bc75879c09098c95c330dfdf052ee";
			final expected = [
				initial, initial,
				"0eecc4599a7a22617fd68cf33b3343617ac0bc985fc53e53b33556a0aa76b597",
				"d96dfced8c1374c1fc0a1b36a54c9555843577ef2e44d2be7ea54c44d1e455e5",
				"56cb3eed2f2e2c8cf0cab1229a512567ae2dde66295e12c1bbd709b9090fe794"
			];
			#end
			for (frame in 1...6)
			{
				update(frame, objects);
				final image = new BitmapData(WIDTH, HEIGHT, true, 0xFF000000 | BACKGROUND);
				image.draw(root, new Matrix(1, 0, 0, 1, 1, 2));
				final pixels = new BytesBuffer();
				for (y in 0...image.height)
					for (x in 0...image.width)
						pixels.addInt32(image.getPixel32(x, y));
				final actual = Sha256.make(pixels.getBytes()).toHex();
				image.dispose();
				if (actual != expected[frame - 1]) throw 'Unexpected Cairo color transform in frame $frame. SHA-256 $actual.';
			}
			checkCallbackMutation();
			Sys.println("PASS Cairo color transforms in BitmapData draws");
			return;
		}

		final app = new Application();
		final window = app.createWindow(cast {
			title: "OpenFL Cairo color transform",
			width: WIDTH,
			height: HEIGHT,
			context: {hardware: false},
			parameters: {}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[0], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		if (window.context.type != "cairo") throw "A Cairo window is required.";
		final stage = window.stage;
		stage.color = BACKGROUND;
		final objects = populate(stage);
		var frame = 0;
		var draws = 0;
		#if (openfl_flight_desktop_bitmap_version || harness_capture)
		final expected = [0, 2, 2, 3, 5, 6, 6];
		#end
		objects.group.addEventListener(RenderEvent.RENDER_CAIRO, event -> {
			final color = objects.group.transform.colorTransform;
			if (event.objectMatrix.tx != objects.group.x || event.objectMatrix.ty != objects.group.y
				|| event.objectColorTransform.redMultiplier != color.redMultiplier || event.objectColorTransform.alphaMultiplier != color.alphaMultiplier)
				throw "Unexpected Cairo render callback transform.";
			draws++;
		});
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			frame++;
			#if (openfl_flight_desktop_bitmap_version || harness_capture)
			if (frame <= expected.length && draws != expected[frame - 1]) throw 'Unexpected Cairo cache callback count $draws at frame $frame.';
			#end
			update(frame, objects);
			if (frame == 7)
			{
				final transform = objects.group.getChildAt(0).transform;
				final color = transform.concatenatedColorTransform;
				if (color.redMultiplier != 1 || color.greenMultiplier != 1 || color.blueMultiplier != 1 || color.alphaMultiplier != 1
					|| color.redOffset != 0 || color.greenOffset != 0 || color.blueOffset != 0 || color.alphaOffset != 0
					|| !transform.pixelBounds.equals(new Rectangle()))
					throw "Unexpected public color transform or pixel bounds after rendering the nested bitmap.";
				Sys.println("OPENFL_CAIRO_COLOR_TRANSFORM_READY");
			}
		});
		app.exec();
	}

	private static function populate(root:DisplayObjectContainer):TintObjects
	{
		final group = new Sprite();
		group.x = 9;
		group.y = 10;
		group.transform.colorTransform = new ColorTransform(0.5, 1, 0.75, 0.75, 25, 4, 5);
		group.graphics.beginFill(0xBA6930);
		group.graphics.drawRect(0, 0, 41, 33);
		group.graphics.endFill();
		final child = new Bitmap(new BitmapData(21, 15, true, 0xAAC06C3C));
		child.x = 14;
		child.y = 11;
		child.transform.colorTransform = new ColorTransform(0.75, 0.75, 1, 1, 16, 0, 7);
		group.addChild(child);
		root.addChild(group);
		final mask = new Shape();
		mask.graphics.beginFill(0);
		mask.graphics.drawRect(12, 12, 37, 30);
		mask.graphics.endFill();
		root.addChild(mask);
		group.mask = mask;

		final field = new TextField();
		field.x = 61;
		field.y = 10;
		field.width = 38;
		field.height = 22;
		field.background = true;
		field.backgroundColor = 0xC89468;
		field.transform.colorTransform = new ColorTransform(0.75, 0.5, 1, 1, 5, 20, 16);
		root.addChild(field);

		final filtered = new Bitmap(new BitmapData(27, 17, false, 0x387AC9));
		filtered.x = 68;
		filtered.y = 38;
		filtered.filters = [new ColorMatrixFilter([
			0, 0, 1, 0, 0,
			0, 1, 0, 0, 0,
			1, 0, 0, 0, 0,
			0, 0, 0, 1, 0
		])];
		filtered.transform.colorTransform = new ColorTransform(0.75, 1, 0.5, 1, 3, 4, 5);
		root.addChild(filtered);
		return {group: group, filtered: filtered};
	}

	private static function update(frame:Int, objects:TintObjects):Void
	{
		switch (frame)
		{
			case 3: objects.group.x += 4;
			case 4: objects.group.transform.colorTransform = new ColorTransform(1, 0.75, 0.5, 0.75, 10, 16, 25);
			case 5: objects.filtered.transform.colorTransform = new ColorTransform(0.5, 0.75, 1, 1, 23, 7, 4);
			default:
		}
	}

	private static function checkCallbackMutation():Void
	{
		final root = new Sprite();
		final shape = new Shape();
		shape.graphics.beginFill(0xC08040);
		shape.graphics.drawRect(0, 0, 8, 8);
		shape.graphics.endFill();
		shape.transform.colorTransform = new ColorTransform(0.5, 1, 1);
		var changed = false;
		shape.addEventListener(RenderEvent.RENDER_CAIRO, _ -> {
			if (changed) return;
			changed = true;
			shape.transform.colorTransform = new ColorTransform(1, 0.5, 1);
		});
		root.addChild(shape);
		final image = new BitmapData(10, 10, true, 0);
		image.draw(root);
		if (image.getPixel32(4, 4) != 0xFF608040) throw "A callback changed the color of a cache already being drawn.";
		image.draw(root);
		if (image.getPixel32(4, 4) != 0xFFC04040) throw "The next draw missed the color assigned in the callback.";
		image.dispose();
	}
}
