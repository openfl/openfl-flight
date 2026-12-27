import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display.CairoRenderer;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.RenderEvent;
import openfl.filters.BitmapFilter;
import openfl.geom.ColorTransform;
import openfl.geom.Point;
import openfl.geom.Rectangle;

class NativeCairoCustomFilterProbe
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final app = new Application();
		final window = app.createWindow(cast {
			title: "OpenFL Cairo custom filter", width: 38, height: 30, context: {hardware: false}, parameters: {}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[Sys.args().length - 1], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		if (window.context.type != "cairo") throw "A Cairo window is required.";
		window.stage.color = 0x243648;

		final direct = new BitmapData(4, 4, true, 0xFF4A8756);
		direct.applyFilter(direct, direct.rect, new Point(), new AccentFilter(0x1E));
		if (direct.getPixel32(2, 2) != 0xFF688756) throw "The custom filter hook was skipped in BitmapData.applyFilter.";
		direct.dispose();

		final root = new Sprite();
		final artwork = new Shape();
		artwork.graphics.beginFill(0x4A8756);
		artwork.graphics.drawRect(4, 3, 18, 13);
		artwork.graphics.endFill();
		artwork.filters = [new AccentFilter(0x22)];
		final cached = new Sprite();
		cached.cacheAsBitmap = true;
		cached.addChild(artwork);
		root.addChild(cached);
		var callbacks = 0;
		final overlay = new Sprite();
		root.addChild(overlay);
		overlay.addEventListener(RenderEvent.RENDER_CAIRO, event -> {
			callbacks++;
			final renderer:CairoRenderer = cast event.renderer;
			renderer.applyMatrix(event.objectMatrix);
			renderer.cairo.setSourceRGB(0.8, 0.4, 0.2);
			renderer.cairo.rectangle(11, 7, 8, 14);
			renderer.cairo.fill();
		});
		final bitmap = new BitmapData(38, 30, false, 0xFF243648);
		bitmap.draw(root);
		if (callbacks != 1 || bitmap.getPixel(5, 5) != 0x6C8756 || bitmap.getPixel(12, 8) != 0xCC6633)
			throw 'Custom filter Cairo draw failed. Callback count $callbacks, artwork ' + StringTools.hex(bitmap.getPixel(5, 5), 6);
		bitmap.dispose();

		window.stage.addChild(root);
		var frame = 0;
		window.stage.addEventListener(Event.ENTER_FRAME, _ -> {
			if (++frame == 2)
			{
				#if harness_capture
				// Reassign the filter to invalidate the reference's enclosing cache.
				artwork.filters = [new AccentFilter(0x30)];
				#else
				final filter:AccentFilter = cast artwork.filters[0];
				filter.accent = 0x30;
				#end
			}
			if (frame == 5)
			{
				if (callbacks < 3) throw "The Stage skipped the Cairo callback.";
				Sys.println("OPENFL_CAIRO_CUSTOM_FILTER_READY");
			}
		});
		app.exec();
	}
}

private class AccentFilter extends BitmapFilter
{
	public var accent(default, set):Int;

	private function set_accent(value:Int):Int
	{
		if (accent != value) __renderDirty = true;
		return accent = value;
	}

	public function new(accent:Int)
	{
		super();
		this.accent = accent;
	}

	public override function clone():BitmapFilter
	{
		return new AccentFilter(accent);
	}

	private override function __applyFilter(destination:BitmapData, source:BitmapData, sourceRect:Rectangle, destPoint:Point):BitmapData
	{
		destination.copyPixels(source, sourceRect, destPoint);
		destination.colorTransform(destination.rect, new ColorTransform(1, 1, 1, 1, accent));
		return destination;
	}
}
