import openfl.Vector;
import openfl.display.BitmapData;
import openfl.display.DisplayObjectContainer;
import openfl.display.Shape;
import openfl.geom.Rectangle;

class StageScale9TriangleFixture
{
	public static function add(root:DisplayObjectContainer, x:Float, y:Float):Void
	{
		final vertices = Vector.ofArray([5.0, 0, 10, 0, 10, 6, 5, 6]);
		final indices = Vector.ofArray([0, 1, 2, 0, 2, 3]);
		final triangle = new Shape();
		triangle.graphics.beginFill(0xE33152);
		triangle.graphics.drawTriangles(Vector.ofArray([5.0, 2, 10, 2, 10, 8]));
		final bounds = triangle.getBounds(triangle);
		if (!bounds.equals(new Rectangle(5, 2, 5, 6))) throw 'Unexpected triangle bounds $bounds.';
		for (row in 0...2)
		{
			final shape = new Shape();
			shape.x = x;
			shape.y = y + row * 10;
			shape.graphics.beginFill(0xCCCC00);
			shape.graphics.drawRect(0, 0, 5, 6);
			shape.graphics.endFill();
			if (row == 0)
			{
				shape.graphics.beginFill(0xE33152);
				shape.graphics.drawTriangles(vertices, indices, null, NEGATIVE);
				shape.graphics.drawTriangles(Vector.ofArray([1.0, 0, 1, 6, 4, 3]), null, null, NEGATIVE);
			}
			else
			{
				final texture = new BitmapData(2, 1, false, 0xFFF97318);
				texture.setPixel(1, 0, 0x4477EE);
				shape.graphics.beginBitmapFill(texture, null, false, false);
				shape.graphics.drawTriangles(vertices, indices, Vector.ofArray([0.0, 0, 1, 0, 1, 1, 0, 1]));
			}
			shape.graphics.endFill();
			shape.graphics.beginFill(0x00CCCC);
			shape.graphics.drawRect(10, 0, 5, 6);
			shape.graphics.endFill();
			shape.scaleX = 2;
			shape.scale9Grid = new Rectangle(5, 2, 5, 2);
			root.addChild(shape);
		}
	}
}
