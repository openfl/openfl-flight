import openfl.display.BitmapData;
import openfl.display.DisplayObjectContainer;
import openfl.display.Shape;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;

class StageScale9BitmapFixture
{
	public static function add(root:DisplayObjectContainer, x:Float, y:Float):Void
	{
		final texture = new BitmapData(3, 1, false, 0xFFFF4433);
		texture.setPixel(1, 0, 0x44CC55);
		texture.setPixel(2, 0, 0x3366FF);
		final shape = new Shape();
		shape.x = x;
		shape.y = y;
		for (repeat in [false, true])
		{
			final top = repeat ? 9 : 0;
			shape.graphics.beginFill(0x99AA11);
			shape.graphics.drawRect(0, top, 5, 8);
			shape.graphics.endFill();
			shape.graphics.beginBitmapFill(texture, new Matrix(5 / 3, 0, 0, 8, 4.75, top), repeat);
			shape.graphics.drawRect(5, top, 5, 8);
			shape.graphics.endFill();
			shape.graphics.beginFill(0x11AA99);
			shape.graphics.drawRect(10, top, 5, 8);
			shape.graphics.endFill();
		}
		shape.scaleX = 2;
		shape.scale9Grid = new Rectangle(5, 4, 5, 9);
		root.addChild(shape);
	}
}
