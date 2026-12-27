import openfl.display.Application;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.filters.BevelFilter;
import openfl.filters.BitmapFilter;
import openfl.filters.BlurFilter;
import openfl.filters.DropShadowFilter;
import openfl.filters.GlowFilter;

/**
	Frame cost of a filter-heavy Stage: N animated sprites carrying quality-3 blur, glow, drop shadow and
	bevel filters in turn. Each sprite's content rotates every frame, so every filter re-runs every frame.
	Usage: app <storage> [counts] [frames]. Prints the mean frame interval per count.
	`app <storage> still` (either order) instead holds a static grid of every glow, shadow, bevel and blur variant and prints
	STAGE_FILTERS_READY, for whole-frame pixel comparison between filter lanes.
**/
class StageFilterBench
{
	private static inline var WARMUP = 10;

	static function main():Void
	{
		final args = Sys.args();
		if (args.contains("still"))
		{
			still(args.filter(arg -> arg != "still")[0]);
			return;
		}
		final counts = (args.length > 1 ? args[1] : "10,50").split(",").map(Std.parseInt);
		final frames = args.length > 2 ? Std.parseInt(args[2]) : 120;
		final app = new Application();
		final window = app.createWindow(cast {width: 640, height: 480, title: "Stage filter bench", storageRoot: args[0],
			flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")});
		final stage = window.stage;
		stage.color = 0x203040;
		var round = 0;
		var frame = 0;
		var last = 0.0;
		var intervals = 0.0;
		var shapes:Array<Shape> = [];
		function build(count:Int):Void
		{
			while (stage.numChildren > 0) stage.removeChildAt(0);
			shapes = [];
			for (index in 0...count)
			{
				final holder = new Sprite();
				holder.x = 40 + index % 10 * 60;
				holder.y = 40 + Std.int(index / 10) * 80;
				final shape = new Shape();
				shape.graphics.beginFill(0xE0A040);
				shape.graphics.drawRect(-14, -10, 28, 20);
				shape.graphics.endFill();
				shape.graphics.beginFill(0x40A0E0, 0.7);
				shape.graphics.drawCircle(8, 6, 9);
				shape.graphics.endFill();
				holder.addChild(shape);
				final filters:Array<BitmapFilter> = switch (index % 4)
				{
					case 0: [new BlurFilter(8, 8, 3)];
					case 1: [new GlowFilter(0xFF4020, 1, 8, 8, 2, 3)];
					case 2: [new DropShadowFilter(5, 45, 0, 0.8, 8, 8, 1, 3)];
					default: [new BevelFilter(4, 45, 0xFFFFFF, 1, 0, 1, 8, 8, 1, 3)];
				};
				holder.filters = filters;
				stage.addChild(holder);
				shapes.push(shape);
			}
		}
		build(counts[0]);
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			final now = haxe.Timer.stamp();
			if (frame > WARMUP) intervals += now - last;
			last = now;
			for (shape in shapes)
				shape.rotation += 3;
			frame++;
			if (frame == WARMUP + frames)
			{
				Sys.println('stage_filters sprites ${counts[round]} quality 3 frame_ms ${Math.round(intervals * 1000000 / (frames - 1)) / 1000}');
				round++;
				if (round == counts.length)
				{
					Sys.exit(0);
					return;
				}
				build(counts[round]);
				frame = 0;
				intervals = 0;
			}
		});
		app.exec();
	}

	private static function still(storage:String):Void
	{
		final app = new Application();
		final window = app.createWindow(cast {width: 640, height: 300, title: "Stage filter lanes", storageRoot: storage,
			flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")});
		final stage = window.stage;
		stage.color = 0x203040;
		final variants:Array<Array<BitmapFilter>> = [
			[new BlurFilter(4, 3, 1)], [new BlurFilter(6, 2, 2)], [new BlurFilter(8, 8, 3)], [new BlurFilter(0, 5, 3)],
			[new GlowFilter(0xFF4020, 1, 8, 8, 2, 3)], [new GlowFilter(0x80F030, 0.8, 4, 3, 1, 1, true)],
			[new GlowFilter(0x2060FF, 1, 6, 6, 3, 2, false, true)], [new GlowFilter(0xFFFF00, 0.7, 5, 5, 2, 3, true, true)],
			[new DropShadowFilter(5, 45, 0, 0.8, 8, 8, 1, 3)], [new DropShadowFilter(4, 120, 0xE05010, 0.9, 4, 3, 1, 2, true)],
			[new DropShadowFilter(6, 30, 0x000080, 1, 6, 6, 2, 3, false, false, true)],
			[new DropShadowFilter(3, 200, 0x00FF00, 1, 3, 3, 1, 1, false, true)],
			[new BevelFilter(4, 45, 0xFFFFFF, 1, 0, 1, 8, 8, 1, 3)], [new BevelFilter(3, 30, 0xFFE0A0, 0.8, 0x3040F0, 0.6, 4, 3, 1, 2, "outer")],
			[new BevelFilter(5, 225, 0xFF00FF, 1, 0x00FFFF, 1, 6, 6, 2, 3, "full")],
			[new BevelFilter(4, 60, 0xFFFFFF, 1, 0, 1, 4, 4, 1, 1, "inner", true)],
			[new GlowFilter(0xFF4020, 1, 8, 8, 2, 3), new BlurFilter(2, 2, 2)], [new BlurFilter(3, 3, 1), new DropShadowFilter(4, 45, 0, 1, 4, 4, 1, 2)]
		];
		for (index in 0...variants.length)
		{
			final holder = new Sprite();
			holder.x = 45 + index % 9 * 68;
			holder.y = 60 + Std.int(index / 9) * 140;
			final shape = new Shape();
			shape.graphics.beginFill(0xE0A040);
			shape.graphics.drawRect(-14, -10, 28, 20);
			shape.graphics.endFill();
			shape.graphics.beginFill(0x40A0E0, 0.7);
			shape.graphics.drawCircle(8, 6, 9);
			shape.graphics.endFill();
			shape.rotation = 15;
			holder.addChild(shape);
			holder.filters = variants[index];
			stage.addChild(holder);
		}
		var frames = 0;
		stage.addEventListener(Event.ENTER_FRAME, _ -> if (++frames == 5) Sys.println("STAGE_FILTERS_READY"));
		app.exec();
	}
}
