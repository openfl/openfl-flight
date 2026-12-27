import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display.DisplayObjectContainer;
import openfl.display.Sprite;
import openfl.display.Tile;
import openfl.display.TileContainer;
import openfl.display.Tilemap;
import openfl.display.Tileset;
import openfl.events.Event;
import openfl.events.RenderEvent;
import openfl.geom.ColorTransform;
import openfl.geom.Rectangle;

class NativeCairoTileColorProbe
{
	private static final background = 0x20344C;

	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final hardware = Sys.args().contains("--hardware");
		final neutral = Sys.args().contains("--neutral");
		var calls = 0;
		if (Sys.args().contains("--bitmap"))
		{
			final root = new Sprite();
			final map = populate(root, neutral, () -> calls++).colored;
			final result = new BitmapData(65, 39, false, 0xFF000000 | background);
			result.draw(root);
			final colors = [result.getPixel(13, 14), result.getPixel(28, 14), result.getPixel(40, 14), result.getPixel(6, 14)];
			final expected = neutral ? [0x406080, 0x604020, 0x406080, background] : [0x303970, 0x453A36, 0x406080, background];
			if (calls != 1 || colors.join(",") != expected.join(",") || map.tileset.bitmapData.getPixel(1, 1) != 0x406080)
				throw 'Unexpected Cairo tile colors or callbacks. $colors, $calls';
			if (!neutral) checkSmoothing();
			Sys.println("PASS Cairo Tilemap color transforms in BitmapData.draw");
			return;
		}
		final app = new Application();
		final window = app.createWindow(cast {
			title: "OpenFL Cairo tile colors", width: 65, height: 39,
			context: {hardware: hardware}, parameters: {}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[Sys.args().length - 1], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		if ((window.context.type == "cairo") == hardware) throw "Unexpected Tilemap render context.";
		final stage = window.stage;
		stage.color = background;
		final maps = populate(stage, neutral, () -> calls++);
		var frame = 0;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			++frame;
			if (!hardware && !neutral && frame <= 5)
			{
				final expected = #if (openfl_flight_desktop_bitmap_version && !openfl_always_render)
					frame == 1 ? 0 : Std.int(Math.max(1, frame - 2))
					#else
					frame - 1
					#end;
				if (calls != expected) throw 'Unexpected Cairo Tilemap callback count $calls in frame $frame.';
			}
			if (!neutral) switch (frame)
			{
				case 3:
					final group = maps.colored.getTileAt(0);
					if (hardware) group.colorTransform = new ColorTransform(0.5, 1, 1, 1, 24);
					else group.colorTransform.redOffset += 8;
				case 4: maps.flagCheck.tileColorTransformEnabled = false;
				default:
			}
			if (frame == 5) Sys.println("OPENFL_CAIRO_TILE_COLOR_READY");
		});
		app.exec();
	}

	private static function populate(root:DisplayObjectContainer, neutral:Bool, onDraw:Void->Void):{colored:Tilemap, flagCheck:Tilemap}
	{
		final atlas = new BitmapData(16, 8, true, 0xFF406080);
		atlas.fillRect(new Rectangle(8, 0, 8, 8), 0xFF604020);
		atlas.fillRect(new Rectangle(8, 0, 2, 2), 0);
		final tileset = new Tileset(atlas, [new Rectangle(0, 0, 8, 8), new Rectangle(8, 0, 8, 8)]);
		final tilemap = new Tilemap(49, 15, tileset, false);
		tilemap.x = 6;
		tilemap.y = 8;
		tilemap.tileColorTransformEnabled = !neutral;
		root.addChild(tilemap);
		final group = new TileContainer(4, 4);
		group.colorTransform = new ColorTransform(0.5, 1, 1, 1, 16);
		final colored = new Tile(0, 1, 0);
		colored.colorTransform = new ColorTransform(1, 0.5, 1, 1, 0, 9, -16);
		group.addTile(colored);
		tilemap.addTile(group);
		final faded = new Tile(1, 19, 4);
		faded.alpha = neutral ? 1 : 0.5;
		faded.colorTransform = new ColorTransform(1, 1, 1, 0.5, 10, 0, 0, 64);
		tilemap.addTile(faded);
		tilemap.addTile(new Tile(0, 31, 4));
		tilemap.addEventListener(RenderEvent.RENDER_CAIRO, _ -> onDraw());
		final flagCheck = new Tilemap(20, 10, tileset, false);
		flagCheck.x = 6;
		flagCheck.y = 25;
		flagCheck.tileColorTransformEnabled = !neutral;
		final toggled = new Tile(0, 2, 1);
		toggled.colorTransform = new ColorTransform(0, 1, 1, 1, 60);
		flagCheck.addTile(toggled);
		root.addChild(flagCheck);
		return {colored: tilemap, flagCheck: flagCheck};
	}

	private static function checkSmoothing():Void
	{
		final image = new BitmapData(2, 2, false, 0xFF000000);
		image.fillRect(new Rectangle(1, 0, 1, 2), 0xFFFFFFFF);
		final map = new Tilemap(8, 8, new Tileset(image, [image.rect]), true);
		final tile = new Tile(0, 0, 0, 4, 4);
		tile.colorTransform = new ColorTransform(2, 0, 0);
		map.addTile(tile);
		final result = new BitmapData(8, 8, true, 0);
		result.draw(map, null, null, null, null, true);
		final transition = result.getPixel(2, 3) >>> 16;
		if (result.getPixel(4, 3) != 0xFF0000 || transition < 55 || transition > 73)
			throw 'Cairo applied a tile color transform before sampling the atlas. $transition';
	}
}
