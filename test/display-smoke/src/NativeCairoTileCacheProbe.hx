import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display.Sprite;
import openfl.display.Tile;
import openfl.display.Tilemap;
import openfl.display.Tileset;
import openfl.events.Event;
import openfl.events.RenderEvent;
import openfl.geom.Rectangle;

class NativeCairoTileCacheProbe
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final app = new Application();
		final window = app.createWindow(cast {
			title: "OpenFL Cairo tile cache", width: 68, height: 42,
			context: {hardware: false}, parameters: {}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[Sys.args().length - 1], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		if (window.context.type != "cairo") throw "A Cairo window is required.";
		final stage = window.stage;
		stage.color = 0x2D3248;
		final parent = new Sprite();
		parent.x = 8;
		parent.y = 12;
		parent.cacheAsBitmap = true;
		stage.addChild(parent);
		final source = atlas(0xFFB5395F, 0xFF458A58, 0xFF4F71AA);
		final tileset = new Tileset(source, [new Rectangle(0, 0, 8, 8), new Rectangle(8, 0, 8, 8)]);
		final map = new Tilemap(40, 15, tileset, false);
		parent.addChild(map);
		final first = new Tile(0, 2, 2);
		map.addTile(first);
		final explicit = new Tile(-1, 13, 2);
		explicit.rect = new Rectangle(8, 0, 8, 8);
		map.addTile(explicit);
		map.addTile(new Tile(2, 24, 2));
		map.addTile(new Tile(1, 5, 4));
		var bakes = 0;
		map.addEventListener(RenderEvent.RENDER_CAIRO, _ -> bakes++);
		var frame = 0;
		final expected = [0, 1, 1, 2, 2, 3, 4, 5, 6, 7, 7];
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			++frame;
			#if (openfl_flight_desktop_bitmap_version && !openfl_always_render)
			if (frame <= expected.length && bakes != expected[frame - 1])
				throw 'Unexpected Cairo Tilemap cache bakes in frame $frame. Expected ${expected[frame - 1]}, got $bakes.';
			#end
			switch (frame)
			{
				case 3: source.fillRect(new Rectangle(0, 0, 8, 8), 0xFFB5752B);
				case 5: tileset.bitmapData = atlas(0xFF8864C0, 0xFF5DA27D, 0xFFB87843);
				case 6: explicit.rect.x = 16;
				case 7: tileset.addRect(new Rectangle(16, 0, 8, 8));
				case 8: map.setTileIndex(first, map.numTiles - 1);
				case 9: first.invalidate();
				case 11: Sys.println("OPENFL_CAIRO_TILE_CACHE_READY");
				default:
			}
		});
		app.exec();
	}

	private static function atlas(first:Int, second:Int, third:Int):BitmapData
	{
		final image = new BitmapData(24, 8, false, first);
		image.fillRect(new Rectangle(8, 0, 8, 8), second);
		image.fillRect(new Rectangle(16, 0, 8, 8), third);
		return image;
	}
}
