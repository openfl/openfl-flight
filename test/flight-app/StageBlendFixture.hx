import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.BlendMode;
import openfl.display.DisplayObjectContainer;
import openfl.display.Shape;
import openfl.display.Sprite;

class StageBlendFixture
{
	public static function addCommands(parent:DisplayObjectContainer, x:Int, y:Int):Shape
	{
		final shape = new Shape();
		shape.x = x;
		shape.y = y;
		shape.graphics.beginFill(0xCC2266);
		shape.graphics.drawRect(0, 0, 10, 6);
		shape.graphics.drawRect(14, 0, 4, 6);
		shape.graphics.endFill();
		shape.graphics.overrideBlendMode(DIFFERENCE);
		shape.graphics.beginFill(0x55CC44);
		shape.graphics.drawRect(4, 0, 10, 6);
		shape.graphics.endFill();
		shape.graphics.overrideBlendMode(INVERT);
		shape.graphics.beginFill(0x225588);
		shape.graphics.drawRect(0, 0, 2, 6);
		shape.graphics.endFill();
		shape.graphics.overrideBlendMode(SUBTRACT);
		shape.graphics.beginFill(0x201144);
		shape.graphics.drawRect(2, 0, 2, 6);
		shape.graphics.endFill();
		parent.addChild(shape);
		final bitmap = new Bitmap(new BitmapData(4, 6, false, 0xFF201144));
		bitmap.x = x + 14;
		bitmap.y = y;
		bitmap.blendMode = SUBTRACT;
		parent.addChild(bitmap);
		return shape;
	}

	public static function add(parent:DisplayObjectContainer, x:Int, y:Int, mode:BlendMode, alpha:Float = 1, scaleY:Float = 1,
		?mask:BlendMode, cache:Bool = false):Void
	{
		final tile = new Sprite();
		tile.x = x;
		tile.y = y;
		tile.scaleY = scaleY;
		tile.graphics.beginFill(0x506070);
		tile.graphics.drawRect(0, 0, 48, 36);
		tile.graphics.endFill();
		parent.addChild(tile);
		final group = new Sprite();
		group.blendMode = mode;
		group.alpha = alpha;
		group.cacheAsBitmap = cache;
		tile.addChild(group);
		for (index in 0...2)
		{
			final fill = new Shape();
			fill.graphics.beginFill(index == 0 ? 0x804020 : 0x4080C0);
			fill.graphics.drawRect(2 + index * 12, 2, 24, 24);
			fill.graphics.endFill();
			if (index == 1 && mask != null)
			{
				fill.blendMode = mask;
				fill.alpha = 0.5;
				if (mode == LAYER && mask == ERASE)
				{
					final clip = new Shape();
					clip.graphics.beginFill(0xFFFFFF);
					clip.graphics.drawCircle(17.5, 15.5, 9);
					clip.graphics.endFill();
					group.addChild(clip);
					fill.mask = clip;
					fill.cacheAsBitmap = true;
				}
			}
			if (index == 1 && mask == null)
			{
				final nested = new Sprite();
				group.addChild(nested);
				nested.addChild(fill);
			}
			else group.addChild(fill);
		}
		final normal = new Sprite();
		normal.graphics.beginFill(0xAA3366);
		normal.graphics.drawRect(40, 2, 6, 24);
		normal.graphics.endFill();
		tile.addChild(normal);
	}
}
