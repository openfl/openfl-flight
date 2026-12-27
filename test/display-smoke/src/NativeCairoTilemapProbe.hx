import haxe.crypto.Sha256;
import haxe.io.BytesBuffer;
import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display.BlendMode;
import openfl.display.CairoRenderer;
import openfl.display.DisplayObjectContainer;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.display.Tile;
import openfl.display.TileContainer;
import openfl.display.Tilemap;
import openfl.display.Tileset;
import openfl.events.Event;
import openfl.events.RenderEvent;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;

class NativeCairoTilemapProbe
{
	private static inline var WIDTH = 72;
	private static inline var HEIGHT = 54;
	private static inline var BACKGROUND = 0x203650;

	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		var calls = 0;
		if (Sys.args().contains("--bitmap"))
		{
			final root = new Sprite();
			final tilemap = populate(root, () -> calls++);
			final expected = [
				"82798bd5357c283d3efc4e41366d9574c25be8990ded17f28bc7fbf842b366a5",
				"b1e95a6d8604a2a27b8ee275697def7294c0f87f8db3c04b575282da41da7725",
				"7003b4a65de665f26a5ac575128101856420f6c88d2d80cd571092fcf39e0aaa",
				"aa0126638470cf0562487b75b0a4cb946846b42a4f62d26e22a9c1b7fa028d18",
				"cf3c4e7f105053af3a9848c30fb29e6b6fd144e09455b487368ef4dc4048133f"
			];
			for (frame in 1...6)
			{
				update(frame, tilemap);
				final image = new BitmapData(WIDTH, HEIGHT, true, 0xFF000000 | BACKGROUND);
				image.draw(root, new Matrix(1, 0, 0, 1, 2, 3), null, null, null, frame > 3);
				if (calls != frame) throw 'Unexpected Cairo Tilemap callback count $calls after draw $frame.';
				final pixels = new BytesBuffer();
				for (y in 0...image.height)
					for (x in 0...image.width)
						pixels.addInt32(image.getPixel32(x, y));
				final actual = Sha256.make(pixels.getBytes()).toHex();
				image.dispose();
				if (actual != expected[frame - 1]) throw 'Unexpected Cairo Tilemap bitmap in frame $frame. SHA-256 $actual.';
			}
			final atlas = new BitmapData(6, 6, false, 0xBA6333);
			final plainTilemap = new Tilemap(12, 12, new Tileset(atlas, [atlas.rect]), false);
			plainTilemap.addTile(new Tile(0, 3, 4));
			final image = new BitmapData(12, 12, true, 0);
			image.draw(plainTilemap);
			if (image.getPixel32(4, 5) != 0xFFBA6333) throw "A tilemap without render listeners did not draw into BitmapData.";
			image.dispose();
			atlas.dispose();
			Sys.println("PASS Cairo Tilemap BitmapData callbacks and pixels");
			return;
		}

		final app = new Application();
		final window = app.createWindow(cast {
			title: "OpenFL Cairo tilemap",
			width: WIDTH,
			height: HEIGHT,
			context: {hardware: false},
			parameters: {}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[0], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		if (window.context.type != "cairo") throw "A Cairo window is required.";
		window.stage.color = BACKGROUND;
		final tilemap = populate(window.stage, () -> calls++);
		var frame = 0;
		window.stage.addEventListener(Event.ENTER_FRAME, _ -> {
			update(++frame, tilemap);
			if (frame == 7)
			{
				final expected = #if (openfl_flight_desktop_bitmap_version && !openfl_always_render) 5 #else 6 #end;
				if (calls != expected) throw 'Unexpected Cairo Tilemap Stage callback count $calls.';
				Sys.println("OPENFL_CAIRO_TILEMAP_READY");
			}
		});
		app.exec();
	}

	private static function populate(root:DisplayObjectContainer, onDraw:Void->Void):Tilemap
	{
		final atlas = new BitmapData(25, 17, true, 0);
		// These translucent colors have exact premultiplied channels.
		atlas.fillRect(new Rectangle(0, 0, 13, 12), 0xAABA6333);
		atlas.fillRect(new Rectangle(2, 5, 8, 7), 0xFFEA9020);
		atlas.fillRect(new Rectangle(13, 1, 12, 13), 0xAA36AB57);
		atlas.fillRect(new Rectangle(16, 4, 7, 8), 0xAA2A6CA2);
		final tileset = new Tileset(atlas, [new Rectangle(1, 1, 12, 11), new Rectangle(13, 1, 12, 13)]);
		final tilemap = new Tilemap(36, 31, tileset, true);
		tilemap.x = 10;
		tilemap.y = 8;
		tilemap.alpha = 0.75;
		final first = new Tile(0, 1, 3);
		tilemap.addTile(first);
		final group = new TileContainer(12, 8, 1.5, 1.5, 0, 2, 1);
		group.alpha = 0.8;
		group.blendMode = BlendMode.MULTIPLY;
		group.addTile(new Tile(1, 1, 0));
		final alternate = new BitmapData(13, 12, true, 0xAAC024AE);
		alternate.fillRect(new Rectangle(4, 2, 8, 8), 0xFFC08821);
		final tail = new Tile(-1, 4, 8);
		tail.rect = new Rectangle(2, 1, 9, 9);
		tail.tileset = new Tileset(alternate);
		group.addTile(tail);
		tilemap.addTile(group);
		tilemap.addTile(new Tile(1, 33, 3));
		final hidden = new Tile(0, 30, 4);
		hidden.visible = false;
		tilemap.addTile(hidden);
		tilemap.addTile(new Tile(102, 4, 17));
		root.addChild(tilemap);

		final mask = new Shape();
		mask.graphics.beginFill(0);
		mask.graphics.drawRect(12, 10, 40, 35);
		mask.graphics.endFill();
		root.addChild(mask);
		tilemap.mask = mask;
		tilemap.addEventListener(RenderEvent.RENDER_CAIRO, event -> {
			final matrix = event.objectMatrix;
			if (matrix.tx != tilemap.x || matrix.ty != tilemap.y) throw "Unexpected Tilemap callback transform.";
			onDraw();
			final renderer:CairoRenderer = cast event.renderer;
			renderer.applyMatrix(matrix);
			renderer.cairo.setSourceRGB(0.8, 0.2, 0.4);
			renderer.cairo.rectangle(32, 16, 10, 4);
			renderer.cairo.fill();
		});
		return tilemap;
	}

	private static function update(frame:Int, tilemap:Tilemap):Void
	{
		switch (frame)
		{
			case 2: tilemap.tileset.bitmapData.fillRect(new Rectangle(1, 2, 8, 5), 0xFF68C8EA);
			case 3: tilemap.getTileAt(0).matrix.tx += 9;
			case 4: tilemap.tileBlendModeEnabled = false;
			case 5: tilemap.tileAlphaEnabled = false;
			default:
		}
	}
}
