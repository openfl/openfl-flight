import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.DisplayObjectContainer;
import openfl.display.Shape;
import openfl.geom.Rectangle;

class BitmapMaskFixture
{
	public static function add(parent:DisplayObjectContainer, x:Int, y:Int, cached:Bool):Void
	{
		final target = new Shape();
		target.graphics.beginFill(0x55CC33);
		target.graphics.drawRect(x, y, 42, 10);
		target.graphics.endFill();
		target.cacheAsBitmap = cached;
		final image = new BitmapData(30, 10, true, 0);
		image.fillRect(new Rectangle(0, 0, 10, 10), 0xFF000000);
		image.fillRect(new Rectangle(10, 0, 10, 10), 0x80000000);
		final mask = new Bitmap(image);
		mask.x = x;
		mask.y = y;
		mask.cacheAsBitmap = cached;
		parent.addChild(target);
		parent.addChild(mask);
		target.mask = mask;
	}
}
