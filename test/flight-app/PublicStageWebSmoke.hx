import js.Browser;
import openfl.Lib;
import openfl.display.Application;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.PNGEncoderOptions;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.display.Tile;
import openfl.display.Tilemap;
import openfl.display.Tileset;
import openfl.events.Event;
import openfl.events.MouseEvent;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;
import openfl.utils.ByteArray;

class PublicStageWebSmoke
{
	static function main():Void
	{
		final app = new Application();
		final window = app.createWindow({width: 160, height: 100, resizable: true, context: {background: 0x111111}});
		final stage = window.stage;
		final root = Lib.current;
		if (Lib.application != app || root.stage != stage || root.parent != stage)
			throw "Lib.current is detached from the application Stage.";

		final sprite = new Sprite();
		sprite.x = 6;
		sprite.y = 3;
		sprite.doubleClickEnabled = true;
		sprite.graphics.beginFill(0x164BDC);
		sprite.graphics.drawRect(8, 6, 45, 30);
		sprite.graphics.endFill();
		final events = new Array<String>();
		for (type in [Event.ADDED, Event.ADDED_TO_STAGE, Event.ENTER_FRAME, Event.FRAME_CONSTRUCTED, Event.EXIT_FRAME, Event.RENDER])
		{
			sprite.addEventListener(type, event -> {
				if (!events.contains(event.type)) events.push(event.type);
				if (event.type == Event.RENDER)
				{
					final expected = [Event.ADDED, Event.ADDED_TO_STAGE, Event.ENTER_FRAME, Event.FRAME_CONSTRUCTED, Event.EXIT_FRAME, Event.RENDER];
					if (events.join(",") != expected.join(",") || sprite.stage != stage) throw 'Unexpected Stage event order $events';
					Browser.document.body.dataset.flightApp = "ready";
				}
			});
		}
		sprite.addEventListener(MouseEvent.MOUSE_DOWN, event -> {
			if (event.target != sprite || event.currentTarget != sprite || event.stageX != 28 || event.stageY != 12
				|| event.localX != 22 || event.localY != 9 || !event.buttonDown)
			{
				throw 'Wrong hit target or coordinates ${event.stageX},${event.stageY},${event.localX},${event.localY}';
			}
		});
		final clicks = new Array<String>();
		for (type in [MouseEvent.MOUSE_UP, MouseEvent.CLICK, MouseEvent.DOUBLE_CLICK])
		{
			sprite.addEventListener(type, event -> {
				if (event.target != sprite || event.currentTarget != sprite || event.buttonDown) throw "Unexpected click state";
				clicks.push(event.type);
				if (event.type == MouseEvent.DOUBLE_CLICK)
				{
					if (clicks.join(",") != "mouseUp,click,mouseUp,click,doubleClick") throw 'Unexpected click order $clicks';
					Browser.document.body.dataset.flightApp = "pass";
				}
			});
		}
		root.addChild(sprite);

		final bitmapData = new BitmapData(18, 14, true, 0xff994010);
		bitmapData.fillRect(new Rectangle(2, 2, 10, 10), 0xffbb304c);
		if (bitmapData.getPixel32(5, 5) != 0xffbb304c) throw "BitmapData pixel mutation failed";
		final encoded = bitmapData.encode(bitmapData.rect, new PNGEncoderOptions());
		if (encoded == null) throw "BitmapData PNG encoding failed";
		final position = encoded.position;
		final rawAlpha = new ByteArray();
		for (_ in 0...(bitmapData.width * bitmapData.height)) rawAlpha.writeByte(128);
		BitmapData.loadFromBytes(encoded, rawAlpha).onError(error -> throw error).onComplete(masked -> {
			if (masked.width != bitmapData.width || masked.height != bitmapData.height || (masked.getPixel32(5, 5) >>> 24) != 128
				|| encoded.position != position || rawAlpha.position != rawAlpha.length) throw "BitmapData PNG alpha decode failed";
			final base64 = haxe.crypto.Base64.encode(encoded);
			BitmapData.loadFromBase64(base64, "image/png").onError(error -> throw error).onComplete(decoded -> {
				if (decoded.getPixel32(5, 5) != 0xffbb304c) throw "BitmapData base64 decode changed the pixel";
				Browser.document.body.dataset.bitmapDecode = "pass";
			});
		});
		final bitmap = new Bitmap(bitmapData);
		bitmap.x = 80;
		bitmap.y = 15;
		root.addChild(bitmap);

		final shape = new Shape();
		shape.graphics.beginFill(0xf0a040);
		shape.graphics.drawRoundRect(0, 0, 22, 14, 14, 6);
		shape.graphics.endFill();
		shape.x = 120;
		shape.y = 16;
		root.addChild(shape);
		final capture = new BitmapData(32, 24, true, 0);
		capture.draw(shape, new Matrix(1, 0, 0, 1, 3, 2));
		if (capture.getPixel32(10, 8) != 0xfff0a040 || capture.getPixel32(0, 0) != 0)
			throw "BitmapData.draw did not capture the attached Shape in local coordinates.";

		final atlas = new BitmapData(20, 10, true, 0xff994010);
		atlas.fillRect(new Rectangle(10, 0, 10, 10), 0xff22cc88);
		final tiles = new Tilemap(40, 20, new Tileset(atlas, [new Rectangle(10, 0, 10, 10)]), false);
		tiles.addTile(new Tile(0));
		tiles.x = 82;
		tiles.y = 70;
		root.addChild(tiles);
		stage.invalidate();
	}
}
