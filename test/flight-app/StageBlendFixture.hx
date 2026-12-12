import openfl.display.BlendMode;
import openfl.display.DisplayObjectContainer;
import openfl.display.Shape;
import openfl.display.Sprite;

class StageBlendFixture
{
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
			}
			group.addChild(fill);
		}
	}
}
