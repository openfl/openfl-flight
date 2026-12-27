import openfl.Lib;
import openfl.display.Application;
import openfl.display.Shape;
import openfl.events.Event;
import openfl.text.TextField;
import openfl.text.TextFormat;

/**
	Frame cost of animated content on the openfl-flight web stage, for weighing the canvas-upload commit
	(openfl._internal.flight.WebGlCanvasCommit). `?mode=shapes&n=N` clears and redraws N Shapes every frame;
	`?mode=text&n=N` changes N TextFields' text every frame. After 60 warm-up frames it times 240 frames and
	writes {median, p95} (ms between frames) to document.title; build with -D openfl_flight_no_canvas_commit
	for the variant without the commit.
**/
class CanvasCommitBench
{
	static inline var WARMUP = 60;
	static inline var FRAMES = 240;

	static function main():Void
	{
		final params = new js.html.URLSearchParams(js.Browser.location.search);
		final mode = params.get("mode") ?? "shapes";
		final count = Std.parseInt(params.get("n") ?? "100");
		final app = new Application();
		final host = js.Browser.document.createDivElement();
		js.Browser.document.body.appendChild(host);
		final window = app.createWindow(cast {width: 640, height: 480, element: host, renderer: "webgl", frameRate: 60, context: {background: 0x203040}});
		final stage = window.stage;
		final shapes:Array<Shape> = [];
		final fields:Array<TextField> = [];
		for (i in 0...count)
		{
			if (mode == "text")
			{
				final field = new TextField();
				field.defaultTextFormat = new TextFormat("_sans", 10, 0xFFFFFF);
				field.width = 60;
				field.height = 14;
				field.x = (i % 10) * 64;
				field.y = Std.int(i / 10) * 16 % 480;
				stage.addChild(field);
				fields.push(field);
			}
			else
			{
				final shape = new Shape();
				shape.x = (i * 37) % 600 + 20;
				shape.y = (i * 53) % 440 + 20;
				stage.addChild(shape);
				shapes.push(shape);
			}
		}
		var frame = 0;
		var last = 0.0;
		final times:Array<Float> = [];
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			frame++;
			for (i in 0...shapes.length)
			{
				final g = shapes[i].graphics;
				g.clear();
				g.beginFill(0xFF0000 + ((frame * 7 + i * 13) % 255) * 0x100, 0.8);
				g.drawCircle(0, 0, 6 + (frame + i) % 10);
				g.endFill();
			}
			for (i in 0...fields.length)
				fields[i].text = 'f$frame i$i';
			final now = haxe.Timer.stamp() * 1000;
			if (frame > WARMUP && frame <= WARMUP + FRAMES) times.push(now - last);
			last = now;
			if (frame == WARMUP + FRAMES)
			{
				times.sort(Reflect.compare);
				final result = {mode: mode, n: count, median: times[times.length >> 1], p95: times[Std.int(times.length * 0.95)]};
				js.Browser.document.title = haxe.Json.stringify(result);
			}
		});
	}
}
