import flash.display.Bitmap;
import flash.display.BitmapData;
import flash.display.BlendMode;
import flash.display.Sprite;
import flash.display.Shape;
import flash.display.StageAlign;
import flash.display.StageScaleMode;
import flash.events.Event;
import flash.external.ExternalInterface;
import flash.geom.ColorTransform;

class FlashDisplayReference extends Sprite {
	static function main() {
		flash.Lib.current.addChild(new FlashDisplayReference());
	}

	final names = ["multiply", "add", "layer-alpha", "layer-erase",
		"normal-alpha", "normal-erase", "normal-half", "layer-half", "cached-half", "nested-color",
		"multiply-half", "add-half", "overlay", "hardlight", "difference", "layer-alpha-full"];

	function new() {
		super();
		addEventListener(Event.ADDED_TO_STAGE, start);
	}

	function start(_) {
		stage.align = StageAlign.TOP_LEFT;
		stage.scaleMode = StageScaleMode.NO_SCALE;
		for (index in 0...names.length) {
			final tile = new Sprite();
			tile.x = (index % 4) * 48;
			tile.y = Std.int(index / 4) * 36;
			tile.graphics.beginFill(0x506070);
			tile.graphics.drawRect(0, 0, 48, 36);
			tile.graphics.endFill();
			addChild(tile);
			final group = new Sprite();
			tile.addChild(group);
			if (names[index] == "nested-color") {
				group.transform.colorTransform = new ColorTransform(0.5, 1, 1, 1, 8);
				final fill = rectangle(2, 2, 12, 12, 0xA05028);
				fill.transform.colorTransform = new ColorTransform(1, 0.5, 0.5, 1, 32);
				group.addChild(fill);
				final bitmap = new Bitmap(new BitmapData(12, 12, false, 0xFFA05028));
				bitmap.x = 16;
				bitmap.y = 2;
				bitmap.transform.colorTransform = new ColorTransform(1, 0.5, 0.5, 1, 32);
				group.addChild(bitmap);
				continue;
			}
			final first = rectangle(2, 2, 24, 24, 0x804020);
			final second = rectangle(14, 2, 24, 24, 0x4080C0);
			group.addChild(first);
			group.addChild(second);
			switch (names[index]) {
				case "multiply" | "multiply-half":
					group.blendMode = BlendMode.MULTIPLY;
					if (names[index] == "multiply-half") group.alpha = 0.5;
				case "add" | "add-half":
					group.blendMode = BlendMode.ADD;
					if (names[index] == "add-half") group.alpha = 0.5;
				case "overlay": group.blendMode = BlendMode.OVERLAY;
				case "hardlight": group.blendMode = BlendMode.HARDLIGHT;
				case "difference": group.blendMode = BlendMode.DIFFERENCE;
				case "layer-alpha" | "layer-erase" | "layer-alpha-full":
					group.blendMode = BlendMode.LAYER;
					second.blendMode = names[index] == "layer-erase" ? BlendMode.ERASE : BlendMode.ALPHA;
					if (names[index] != "layer-alpha-full") second.alpha = 0.5;
				case "normal-alpha" | "normal-erase":
					second.blendMode = names[index] == "normal-alpha" ? BlendMode.ALPHA : BlendMode.ERASE;
					second.alpha = 0.5;
				case "normal-half" | "layer-half" | "cached-half":
					group.alpha = 0.5;
					if (names[index] == "layer-half") group.blendMode = BlendMode.LAYER;
					if (names[index] == "cached-half") group.cacheAsBitmap = true;
			}
		}
		if (ExternalInterface.available) addEventListener(Event.ENTER_FRAME, report);
	}

	function report(_) {
		removeEventListener(Event.ENTER_FRAME, report);
		final image = new BitmapData(192, 144, false, 0);
		image.draw(this);
		final values = {};
		for (index in 0...names.length) {
			final x = (index % 4) * 48;
			final y = Std.int(index / 4) * 36 + 8;
			Reflect.setField(values, names[index], [for (column in [8, 18, 32, 42]) StringTools.hex(image.getPixel(x + column, y), 6)]);
		}
		ExternalInterface.call("reportFlash", haxe.Json.stringify(values));
	}

	function rectangle(x:Int, y:Int, width:Int, height:Int, color:Int):Shape {
		final shape = new Shape();
		shape.x = x;
		shape.y = y;
		shape.graphics.beginFill(color);
		shape.graphics.drawRect(0, 0, width, height);
		shape.graphics.endFill();
		return shape;
	}
}
