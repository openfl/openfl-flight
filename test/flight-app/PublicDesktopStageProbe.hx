import openfl.Lib;
import openfl.display.Application;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.Sprite;
import openfl.display.Tile;
import openfl.display.Tilemap;
import openfl.display.Tileset;
import openfl.events.Event;
import openfl.events.MouseEvent;
import openfl.geom.Rectangle;

class PublicDesktopStageProbe
{
	static function main():Void
	{
		final app = new Application();
		final backend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND");
		final window = app.createWindow({title: "OpenFL Flight frame smoke", width: 160, height: 100,
			resizable: true, storageRoot: Sys.args()[0], flightBackend: backend, context: {background: 0x111111}});
		final stage = window.stage;
		final root = Lib.current;
		if (Lib.application != app || root.stage != stage || root.parent != stage || stage.nativeWindow.stage != stage)
			throw "The public desktop application did not attach its document and native window to Stage.";

		final sprite = new Sprite();
		sprite.x = 76;
		sprite.y = 20;
		sprite.graphics.beginFill(0x29A86F);
		sprite.graphics.drawRect(0, 0, 30, 24);
		sprite.graphics.endFill();
		root.addChild(sprite);

		final bitmap = new Bitmap(new BitmapData(20, 20, true, 0xFF994010));
		bitmap.x = 115;
		bitmap.y = 20;
		root.addChild(bitmap);

		final atlas = new BitmapData(12, 12, true, 0xFF2255CC);
		final tiles = new Tilemap(20, 20, new Tileset(atlas, [new Rectangle(0, 0, 12, 12)]), false);
		tiles.x = 145;
		tiles.y = 20;
		tiles.addTile(new Tile(0));
		root.addChild(tiles);

		var resized = false;
		var presented = false;
		var clicked = false;
		var entering = false;
		var leaving = false;
		final deadline = Sys.time() + 10;
		stage.addEventListener(Event.RESIZE, _ -> {
			if (stage.stageWidth != 200 || stage.stageHeight != 120) throw "The native window resize did not reach Stage.";
			resized = true;
		});
		root.addEventListener(Event.ENTER_FRAME, _ -> {
			if (Sys.time() >= deadline) throw "Timed out waiting for the desktop click.";
			entering = true;
			leaving = false;
			if (!presented) stage.invalidate();
		});
		root.addEventListener(Event.EXIT_FRAME, _ -> {
			if (!entering) throw "EXIT_FRAME preceded ENTER_FRAME.";
			leaving = true;
		});
		root.addEventListener(Event.RENDER, _ -> {
			if (!entering || !leaving) throw "RENDER preceded ENTER_FRAME or EXIT_FRAME.";
			if (resized && !presented)
			{
				presented = true;
				Sys.println("OPENFL_FLIGHT_NATIVE_FRAME_READY");
			}
		});
		sprite.addEventListener(MouseEvent.CLICK, event -> {
			if (event.target != sprite || event.stageX != 85 || event.stageY != 28 || event.localX != 9 || event.localY != 8)
				throw "The desktop click did not reach the transformed Sprite.";
			clicked = true;
			window.close();
		});
		window.resize(200, 120);
		if (app.exec() != 0 || !presented || !clicked || app.window != null) throw "The public desktop window loop did not complete.";
		Sys.println('PASS public desktop Stage on $backend');
	}
}
