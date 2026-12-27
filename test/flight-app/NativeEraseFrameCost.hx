import haxe.Timer;
import openfl.display.Application;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.events.Event;

class NativeEraseFrameCost
{
	static function main():Void
	{
		final backend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND");
		final app = new Application();
		final window = app.createWindow(cast {title: "200 ERASE sprites", width: 320, height: 160, frameRate: 0,
			flightBackend: backend, storageRoot: Sys.args()[0], context: {background: 0x506070}});
		final layer = new Sprite();
		layer.blendMode = LAYER;
		layer.graphics.beginFill(0x804020);
		layer.graphics.drawRect(0, 0, 320, 160);
		layer.graphics.endFill();
		window.stage.addChild(layer);

		final masks = [];
		for (index in 0...200)
		{
			final mask = new Sprite();
			final fill = new Shape();
			fill.graphics.beginFill(0xFFFFFF, 0.5);
			fill.graphics.drawRect(0, 0, 12, 12);
			fill.graphics.endFill();
			mask.addChild(fill);
			mask.x = (index % 20) * 16;
			mask.y = Std.int(index / 20) * 16;
			mask.blendMode = ERASE;
			layer.addChild(mask);
			masks.push(mask);
		}

		var frame = 0;
		var previous = 0.0;
		final samples = [];
		window.stage.addEventListener(Event.ENTER_FRAME, _ -> {
			final now = Timer.stamp();
			// Measure a complete frame interval after the renderer and pipeline caches have warmed.
			if (frame > 20) samples.push((now - previous) * 1000);
			previous = now;
			if (samples.length == 60)
			{
				samples.sort(Reflect.compare);
				Sys.println(haxe.Json.stringify({backend: backend, sprites: masks.length, samples: samples.length,
					medianMs: (samples[29] + samples[30]) / 2, p95Ms: samples[56]}));
				window.close();
				return;
			}
			// Animate the same one-pixel offset to keep all mask passes live.
			for (index in 0...masks.length) masks[index].x = (index % 20) * 16 + (frame & 1);
			frame++;
		});
		app.exec();
	}
}
