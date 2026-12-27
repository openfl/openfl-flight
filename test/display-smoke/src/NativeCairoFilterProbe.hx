import haxe.crypto.Sha256;
import haxe.io.BytesBuffer;
import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display.CairoRenderer;
import openfl.display.DisplayObjectContainer;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.RenderEvent;
import openfl.filters.BitmapFilter;
import openfl.filters.BlurFilter;
import openfl.filters.ColorMatrixFilter;
import openfl.filters.DropShadowFilter;
import openfl.filters.GlowFilter;
import openfl.geom.ColorTransform;

class NativeCairoFilterProbe
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final calls:Array<String> = [];
		final tinted = Sys.args().contains("--tint");
		if (Sys.args().contains("--bitmap"))
		{
			final expected = tinted ? [
				"371b535ee65cd038973f11c87995d4cd1c3f2d0dc65671bcac7140a19fe4c4f0",
				"371b535ee65cd038973f11c87995d4cd1c3f2d0dc65671bcac7140a19fe4c4f0",
				"e71ef529f6f7c6bc6141d042169701a9bd93821e5d81d6e178ff76c02046ac84",
				"7e250d2932a2c969460d9627eaddaac46717146c498ecc5380a94411437a17c2"
			] : [
				"8c57db7651c3ffb17c6c55d785d6ddf8aebb8bebd29415465506fa28f7430609",
				"8c57db7651c3ffb17c6c55d785d6ddf8aebb8bebd29415465506fa28f7430609",
				"d08b81a88e3ce640b87bd7c320349c2aea899bde36ead5668f4abe69f75fd3a6",
				"35e15c215890ad4c7235eb3e6ab058421d8949b41af1f0f5c14a4efcf7d182be"
			];
			final root = new Sprite();
			final groups = populate(root, null, calls, tinted);
			for (frame in 1...5)
			{
				update(frame, groups, tinted);
				final capture = new BitmapData(190, 68, true, 0);
				capture.draw(root);
				report(frame, calls, true);
				final bytes = new BytesBuffer();
				for (y in 0...capture.height)
					for (x in 0...capture.width)
						bytes.addInt32(capture.getPixel32(x, y));
				final digest = Sha256.make(bytes.getBytes()).toHex();
				capture.dispose();
				if (digest != expected[frame - 1]) throw 'Unexpected Cairo filter pixels in frame $frame. $digest';
				Sys.println(digest);
			}
			return;
		}

		final app = new Application();
		final window = app.createWindow(cast {
			title: tinted ? "OpenFL Cairo tinted filters" : "OpenFL Cairo filters",
			width: 190,
			height: 68,
			context: {hardware: false},
			parameters: {}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[Sys.args().length - 1], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		if (window.context.type != "cairo") throw "A Cairo window is required.";
		final stage = window.stage;
		final groups = populate(stage, window.context.cairo, calls, tinted);
		var frame = 0;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			if (++frame > 1 && frame <= 5) report(frame - 1, calls, false, tinted);
			if (frame <= 4)
			{
				stage.color = 0x182838 + frame;
				update(frame, groups, tinted);
			}
			if (frame == 5) Sys.println(tinted ? "OPENFL_CAIRO_TINTED_FILTER_READY" : "OPENFL_CAIRO_FILTER_READY");
		});
		app.exec();
	}

	private static function populate(root:DisplayObjectContainer, screen:Dynamic, calls:Array<String>, tinted:Bool):Array<Sprite>
	{
		final groups:Array<Sprite> = [];
		final filters:Array<Array<BitmapFilter>> = [
			[new BlurFilter(6, 4, 2), new ColorMatrixFilter([
				0, 0, 1, 0, 0,
				0, 1, 0, 0, 0,
				1, 0, 0, 0, 0,
				0, 0, 0, 1, 0
			])],
			[new GlowFilter(0x9267FE, 0.65, 6, 4, 2, 2)],
			[new DropShadowFilter(5, 225, 0x602010, 0.65, 4, 6, 2, 2)],
			[new DropShadowFilter(6, 38, 0xF0CA22, 0.8, 4, 4, 1, 3)]
		];
		for (index in 0...filters.length)
		{
			final owner = new Sprite();
			owner.x = 11 + index * 43;
			owner.y = 21;
			owner.filters = filters[index];
			if (tinted) switch (index)
			{
				case 1: owner.transform.colorTransform = new ColorTransform(0.75, 0.5, 1, 0.75, 23, 16, 5);
				case 2: owner.transform.colorTransform = new ColorTransform(1, 1, 1, 0.625);
				case 3: owner.transform.colorTransform = new ColorTransform(0.5, 1, 0.75, 1, 37, 2, 16, 8);
				default:
			}
			root.addChild(owner);
			final child = new Shape();
			child.x = 3;
			child.y = 4;
			paint(child, 0x246398);
			owner.addChild(child);
			owner.addEventListener(RenderEvent.RENDER_CAIRO, event -> {
				if (event.objectMatrix.tx != owner.x || event.objectMatrix.ty != owner.y) throw "Unexpected filter owner matrix.";
				final renderer:CairoRenderer = cast event.renderer;
				calls.push('$index ' + (renderer.cairo == screen ? "screen" : "image"));
			});
			child.addEventListener(RenderEvent.RENDER_CAIRO, event -> {
				if (event.objectMatrix.tx != owner.x + child.x || event.objectMatrix.ty != owner.y + child.y) throw "Unexpected filter child matrix.";
				final renderer:CairoRenderer = cast event.renderer;
				calls.push('$index child');
				renderer.applyMatrix(event.objectMatrix);
				renderer.cairo.setSourceRGBA(0.8, 0.2, 0.4, 0.65);
				renderer.cairo.rectangle(10, 7, 8, 4);
				renderer.cairo.fill();
			});
			groups.push(owner);
		}
		return groups;
	}

	private static function update(frame:Int, groups:Array<Sprite>, tinted:Bool):Void
	{
		if (frame == 3)
		{
			paint(cast groups[0].getChildAt(0), 0x708024);
			if (tinted) groups[3].transform.colorTransform = new ColorTransform(0.75, 0.75, 1, 1, 16, 18, 4);
		}
		if (frame == 4) groups[3].x += 7;
	}

	private static function report(frame:Int, calls:Array<String>, bitmap:Bool = false, tinted:Bool = false):Void
	{
		final actual = calls.join("|");
		final expected = if (bitmap) "0 image|0 child|0 image|1 image|1 child|1 image|2 image|2 child|2 image|3 image|3 child|3 image"
		else switch (frame)
		{
			case 1: "0 image|0 child|0 screen|1 image|1 child|1 screen|2 image|2 child|2 screen|3 image|3 child|3 screen";
			case 2, 4: "0 screen|1 screen|2 screen|3 screen";
			case 3: "0 image|0 child|0 screen|1 screen|2 screen|" + (tinted ? "3 image|3 child|3 screen" : "3 screen");
			default: throw 'Unexpected filter fixture frame $frame.';
		};
		if (actual != expected) throw 'Unexpected Cairo filter callbacks in frame $frame. $actual';
		Sys.println('frame $frame $actual');
		calls.resize(0);
	}

	private static function paint(shape:Shape, color:Int):Void
	{
		shape.graphics.clear();
		shape.graphics.beginFill(color);
		shape.graphics.drawRect(0, 0, 14, 12);
		shape.graphics.endFill();
	}
}
